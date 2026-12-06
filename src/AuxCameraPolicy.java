import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class AuxCameraPolicy {
    private static final int HIDDEN_ID_PERMITTED = 1;
    private static final String SECTION = "Policy Type : ";
    private static final String HIDDEN_SECTION = SECTION + "HIDDEN_ID_PERMITTED";
    private static final String VERSION = "Current list : version - ";
    private static final Pattern ROW = Pattern.compile("(\\S+)\\s+arg1:\\s*(\\d+)\\s+arg2:\\s*(.*)");
    private static final Pattern PACKAGE = Pattern.compile("[A-Za-z0-9_]+(?:\\.[A-Za-z0-9_]+)+");

    private static List<String> readWorker() throws Exception {
        Process process = new ProcessBuilder("/system/bin/dumpsys", "-t", "5", "media.camera.worker")
                .redirectError(ProcessBuilder.Redirect.INHERIT)
                .start();
        List<String> lines = new ArrayList<>();
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
            String line;
            while ((line = reader.readLine()) != null) {
                lines.add(line);
            }
        }
        if (process.waitFor() != 0) {
            throw new IOException("Falha ao consultar media.camera.worker");
        }
        return lines;
    }

    private static Map<String, String> policy(List<String> lines) {
        Map<String, String> entries = new LinkedHashMap<>();
        boolean inSection = false;
        boolean hasVersion = false;
        for (String raw : lines) {
            String line = raw.trim();
            if (line.startsWith(SECTION)) {
                if (inSection) {
                    break;
                }
                inSection = line.equals(HIDDEN_SECTION);
            } else if (inSection && line.startsWith(VERSION)) {
                hasVersion = line.substring(VERSION.length()).matches("\\d+");
            } else if (inSection && !line.isEmpty()) {
                Matcher row = ROW.matcher(line);
                if (!row.matches() || row.group(3).contains(";")) {
                    throw new IllegalArgumentException("Entrada incompatível na política Samsung");
                }
                String name = new String(Base64.getDecoder().decode(row.group(1)), StandardCharsets.UTF_8);
                String parameters = "pkgNameHint=" + row.group(2) + ";";
                if (!row.group(3).isEmpty()) {
                    parameters += "extra=" + row.group(3) + ";";
                }
                if (!PACKAGE.matcher(name).matches() || entries.putIfAbsent(name, parameters) != null) {
                    throw new IllegalArgumentException("Pacote inválido ou duplicado na política Samsung");
                }
            }
        }
        if (!hasVersion || entries.isEmpty()) {
            throw new IllegalArgumentException("Política Samsung ausente ou incompleta");
        }
        return entries;
    }

    private static Set<String> configuredPackages(Path config) throws IOException {
        Set<String> packages = new LinkedHashSet<>();
        for (String raw : Files.readAllLines(config, StandardCharsets.UTF_8)) {
            String name = raw.split("#", 2)[0].trim();
            if (!name.isEmpty()) {
                if (!PACKAGE.matcher(name).matches()) {
                    throw new IllegalArgumentException("Pacote inválido em " + config + ": " + name);
                }
                packages.add(name);
            }
        }
        return packages;
    }

    private static void publish(Map<String, String> entries) throws Exception {
        Class<?> binderType = Class.forName("android.os.IBinder");
        Object binder = Class.forName("android.os.ServiceManager").getMethod("getService", String.class)
                .invoke(null, "media.camera");
        if (binder == null) {
            throw new IllegalStateException("CameraService indisponível");
        }
        Object service = Class.forName("android.hardware.ICameraService$Stub")
                .getMethod("asInterface", binderType).invoke(null, binder);
        Method notify = Class.forName("android.hardware.ICameraService")
                .getMethod("notifyPkgListParamChange", int.class, String[].class, String[].class);
        notify.invoke(service, HIDDEN_ID_PERMITTED, entries.keySet().toArray(new String[0]),
                entries.values().toArray(new String[0]));
    }

    private static boolean apply(Path state, String bootId, Set<String> packages) throws Exception {
        for (int attempt = 0; attempt < 3; attempt++) {
            List<String> dump = readWorker();
            Map<String, String> original = policy(dump);
            Map<String, String> merged = new LinkedHashMap<>(original);
            packages.forEach(name -> merged.putIfAbsent(name, "pkgNameHint=2;"));
            if (merged.equals(original)) {
                return false;
            }

            // Leave enough state to undo a Binder update even if the caller is interrupted.
            Path staging = Files.createTempFile(state.getParent(), ".aux-policy-", ".tmp");
            try {
                dump.add(0, bootId);
                Files.write(staging, dump, StandardCharsets.UTF_8);
                Files.move(staging, state, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } finally {
                Files.deleteIfExists(staging);
            }
            publish(merged);
            if (original.equals(policy(readWorker()))) {
                System.out.println("Política auxiliar publicada: " + original.size()
                        + " entradas Samsung, " + (merged.size() - original.size()) + " adicionais.");
                return true;
            }
        }
        throw new IOException("A política do worker mudou durante a publicação");
    }

    private static void restore(Path state, String bootId) throws Exception {
        if (!Files.exists(state)) {
            return;
        }
        List<String> baseline = Files.readAllLines(state, StandardCharsets.UTF_8);
        if (baseline.isEmpty()) {
            throw new IOException("Cópia da política Samsung vazia");
        }
        if (baseline.remove(0).equals(bootId)) {
            for (int attempt = 0; attempt < 3; attempt++) {
                Map<String, String> current;
                try {
                    current = policy(readWorker());
                } catch (Exception error) {
                    // The snapshot belongs to this boot and predates the camera service update.
                    publish(policy(baseline));
                    break;
                }
                publish(current);
                if (current.equals(policy(readWorker()))) {
                    break;
                }
                if (attempt == 2) {
                    throw new IOException("A política do worker mudou durante a restauração");
                }
            }
            System.out.println("Política Samsung restaurada.");
        }
        Files.delete(state);
    }

    public static void main(String[] args) throws Exception {
        if (args.length != 2 || !(args[0].equals("apply") || args[0].equals("restore"))) {
            throw new IllegalArgumentException("Uso: AuxCameraPolicy apply|restore <diretório do módulo>");
        }
        Path module = Paths.get(args[1]);
        Path state = module.resolve(".aux-policy");
        String bootId = Files.readAllLines(Paths.get("/proc/sys/kernel/random/boot_id")).get(0);
        if (args[0].equals("restore")) {
            restore(state, bootId);
        } else {
            Set<String> packages = configuredPackages(module.resolve("aux-packages.conf"));
            if (packages.isEmpty() || !apply(state, bootId, packages)) {
                restore(state, bootId);
            }
        }
    }
}
