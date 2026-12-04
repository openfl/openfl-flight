package org.apache.royale.compiler.internal.scopes;

import java.io.IOException;
import java.util.HashSet;
import java.util.Properties;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;
import org.apache.royale.compiler.definitions.INamespaceDefinition;
import org.apache.royale.compiler.internal.projects.CompilerProject;
import org.apache.royale.compiler.projects.ICompilerProject;

public final class OpenFLAliases {
    private static final Properties aliases = new Properties();
    private static final Set<String> packages = new HashSet<>();
    private static final Set<String> canonicalPackages = new HashSet<>();
    static {
        final String filename = System.getProperty("openfl.alias.swc");
        if (filename != null) {
            try (ZipFile swc = new ZipFile(filename)) {
                final ZipEntry entry = swc.getEntry("META-INF/openfl-flash-aliases.properties");
                if (entry == null) throw new IOException("Missing Flash alias map in " + filename);
                try (var stream = swc.getInputStream(entry)) {
                    aliases.load(stream);
                }
            } catch (IOException error) {
                throw new ExceptionInInitializerError(error);
            }
            for (String key : aliases.stringPropertyNames()) {
                int separator = key.lastIndexOf('.');
                if (separator >= 0) packages.add(key.substring(0, separator));
                final String canonical = aliases.getProperty(key);
                canonicalPackages.add(canonical.substring(0, canonical.lastIndexOf('.')));
            }
        }
    }
    public static String name(String name) {
        if (name.endsWith(".*")) return packageName(name.substring(0, name.length() - 2)) + ".*";
        return aliases.getProperty(name, name);
    }
    public static String packageName(String name) {
        return packages.contains(name) ? "openfl." + name.substring(6) : name;
    }
    public static String packageName(String name, String baseName) {
        final String canonical = aliases.getProperty(name + "." + baseName);
        if (canonical != null && canonical.endsWith("." + baseName))
            return canonical.substring(0, canonical.lastIndexOf('.'));
        return packageName(name);
    }
    public static boolean isFlashPackage(String name) {
        return packages.contains(name);
    }
    public static boolean isMappedPackage(String name) {
        return packages.contains(name) || canonicalPackages.contains(name);
    }
    static Set<INamespaceDefinition> namespaces(ICompilerProject project, Set<INamespaceDefinition> original, String baseName) {
        if (original == null || aliases.isEmpty()) return original;
        Set<INamespaceDefinition> result = null;
        for (INamespaceDefinition ns : original) {
            if (!ns.isPublicOrInternalNamespace()) continue;
            String name = packageName(ns.getURI(), baseName);
            if (name.equals(ns.getURI())) continue;
            if (result == null) result = new HashSet<>(original);
            result.remove(ns);
            result.add(((CompilerProject)project).getWorkspace().getPackageNamespaceDefinitionCache().get(name, false));
        }
        return result == null ? original : result;
    }
}
