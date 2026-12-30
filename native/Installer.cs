using System;
using System.Diagnostics;
using System.IO;
using System.Security.Cryptography;
using System.Windows.Forms;

// Launched from a fresh directory adjacent to the portable game.
// Only replace the launching process, after it exits, on the same volume.
static class Installer {
    static bool Same(string a, string b) {
        return String.Equals(Path.GetFullPath(a), Path.GetFullPath(b), StringComparison.OrdinalIgnoreCase);
    }
    static bool Valid(string file, string expected) {
        using (var hash = SHA256.Create())
        using (var stream = File.OpenRead(file)) {
            var actual = BitConverter.ToString(hash.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
            return actual == expected;
        }
    }
    static int Main(string[] args) {
        if (args.Length != 5) return 1;
        bool committed = false;
        string installed = null;
        try {
            var game = Path.GetFullPath(args[1]);
            var stage = new DirectoryInfo(args[2]);
            if (!Same(stage.Parent.FullName, Path.GetDirectoryName(game)) ||
                !stage.Name.StartsWith(".superjoker-", StringComparison.Ordinal) ||
                !Same(stage.FullName, Path.GetDirectoryName(Application.ExecutablePath)) ||
                (stage.Attributes & FileAttributes.ReparsePoint) != 0) return 2;
            string source = Path.Combine(stage.FullName, "new.exe");
            string backup = Path.Combine(stage.FullName, "old.exe");
            string ready = Path.Combine(stage.FullName, "ready");
            using (Process parent = Process.GetProcessById(int.Parse(args[0]))) {
                if (!Same(parent.MainModule.FileName, game) || !Valid(source, args[3]) ||
                    File.Exists(backup) || File.Exists(ready)) return 3;
                File.WriteAllText(ready, args[4]);
                if (!parent.WaitForExit(30000)) return 4;
            }
            committed = true;
            if (!Valid(source, args[3])) throw new InvalidDataException();
            File.Replace(source, game, backup);
            if (!Valid(game, args[3])) throw new InvalidDataException();
            string canonical = Path.Combine(stage.Parent.FullName, "超级小丑.exe");
            installed = game;
            if (!Same(game, canonical) && !File.Exists(canonical) && !Directory.Exists(canonical)) {
                File.Move(game, canonical);
                installed = canonical;
            }
            using (var next = Process.Start(new ProcessStartInfo(installed) {
                WorkingDirectory = stage.Parent.FullName, UseShellExecute = false
            })) {
                if (next == null || (next.WaitForExit(1500) && next.ExitCode != 0))
                    throw new InvalidOperationException();
            }
            return 0;
        } catch (Exception) {
            if (committed) {
                string backup = Path.Combine(args[2], "old.exe");
                try {
                    if (File.Exists(backup)) {
                        if (installed != null && !Same(installed, args[1]) && !File.Exists(args[1])) File.Move(installed, args[1]);
                        if (File.Exists(args[1])) File.Replace(backup, args[1], null);
                        else File.Move(backup, args[1]);
                    }
                } catch (Exception) {
                    MessageBox.Show("Update failed. Backup: " + backup, "Super Joker");
                    return 6;
                }
                MessageBox.Show("Update failed. The previous version was retained.", "Super Joker");
            }
            return 5;
        }
    }
}
