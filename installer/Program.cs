using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

// Use the modern .NET Framework path handling for deep extraction folders.
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.7.2")]
[assembly: AssemblyTitle("Cash Run Map Pack")]
[assembly: AssemblyProduct("Standard Procedures Mods")]
[assembly: AssemblyVersion("1.14.2.0")]

internal static class Package {
    internal const string Title = "Cash Run Map Pack";
    internal const string GameExe = "Standard_Procedures.exe";
    internal const string Version = "1.14.2";
    const string PackName = "Standard_Procedures.pck";
    const string PatchedPack = "DE33E44DF9B9F4ABC2BEE93E3AF610359467D232711A43F84079CC83DB2D2B4E";
    const string PatchDigest = "497DEE5DB025DC0919FA3CC66ED4811413D397DAF91590B0EBB6F295BCB65DC9";
    const string Builder = "Double Stitch/tools/prepare.gd";
    const string Wardrobe = "Double Stitch/mod/wardrobe.gd";
    const string FieldKit = "Field Kit/Armory/register.gd";
    const string Marker = "; " + Title + " " + Version;
    static readonly UTF8Encoding Utf8 = new UTF8Encoding(false);
    static readonly string Home = AppDomain.CurrentDomain.BaseDirectory;
    internal static string Source, Root, Desktop, ActiveVersion=Version, TestRoot;
    internal static bool Ready, Test;
    internal static int Result = 1;
    static readonly Dictionary<string, string> GameFiles = new Dictionary<string, string> {
        {"Standard_Procedures.exe", "207D3CE20528B82A45FEC2302B11E8E4949BC0E2657B1F08350097A3DC34409C"},
        {PackName, "5B502A374C48D76CCC5DEA01EA95563EF97E12602E9D4F0D2C01AA4BF6E0A2B3"},
        {"libdd3d.windows.template_release.x86_64.dll", "C2DAA6BA64696F1B5AEBD84E19331FBDFA31CE8745F48203B6F2E628507D7043"},
        {"libgodotsteam.windows.template_release.x86_64.dll", "176A0CC3B9C8E0F29C58126A98F0ED28EB772D0C859AAA8F894011BD54C94873"},
        {"steam_api64.dll", "8DE54D32508E216C9135B8BF025749243D44E404C1C22A8E5FE35ACECABE7A9C"}
    };
    static bool HasGame(string p) {
        return !String.IsNullOrWhiteSpace(p) && File.Exists(Path.Combine(p, GameExe));
    }
    static string FindSteamGame() {
        const string key = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 3585490";
        foreach (var view in new[] {RegistryView.Registry64, RegistryView.Registry32}) {
            using (var hive = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view))
            using (var game = hive.OpenSubKey(key)) {
                string candidate = game == null ? null : game.GetValue("InstallLocation") as string;
                if (HasGame(candidate)) return candidate;
            }
        }
        var library = new List<string>();
        foreach (string root in new[] {
            Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam","SteamPath",null) as string,
            Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Valve\Steam","InstallPath",null) as string
        }) {
            if (String.IsNullOrWhiteSpace(root)) continue;
            library.Add(root);
            foreach (string dir in new[]{"steamapps","config"}) {
                string vdf = Path.Combine(root,dir,"libraryfolders.vdf");
                if (!File.Exists(vdf)) continue;
                foreach (string line in File.ReadLines(vdf)) {
                    Match m = Regex.Match(line, @"^\s*""path""\s+""([^""]+)""");
                    if (m.Success) library.Add(m.Groups[1].Value.Replace(@"\\", @"\"));
                }
            }
        }
        foreach (string root in library) {
            string candidate = Path.Combine(root,@"steamapps\common\Standard Procedures");
            if (HasGame(candidate)) return candidate;
        }
        return "";
    }

    internal static void Regular(string path) {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Unexpected link at " + path);
    }
    // Never write through a junction or inside a Steam library.
    internal static void CheckDestination(string path) {
        string dest = Path.GetFullPath(path).TrimEnd('\\');
        string src = String.IsNullOrWhiteSpace(Source) ? "" : Path.GetFullPath(Source).TrimEnd('\\');
        if ((dest + "\\").StartsWith(src + "\\", StringComparison.OrdinalIgnoreCase) ||
            (src + "\\").StartsWith(dest + "\\", StringComparison.OrdinalIgnoreCase))
            throw new IOException("Keep the mod folder separate from the Steam game folder.");
        for (var item = new DirectoryInfo(dest); item != null; item = item.Parent) {
            if (item.Name.Equals("steamapps", StringComparison.OrdinalIgnoreCase) ||
                File.Exists(Path.Combine(item.FullName,"steam.exe")) || HasGame(item.FullName))
                throw new IOException("Extract the mod into its own folder outside Steam.");
            if (item.Exists) Regular(item.FullName);
        }
    }
    internal static bool Valid(string path, string expected) {
        if (!File.Exists(path)) return false;
        Regular(path);
        using (var hash = SHA256.Create())
        using (var f = File.OpenRead(path))
            return BitConverter.ToString(hash.ComputeHash(f)).Replace("-","") == expected;
    }
    internal static Stream Resource(string name) {
        return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
    }
    internal static Dictionary<string,string> Manifest() {
        var files = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        using (var reader = new StreamReader(Resource("files"))) {
            string line;
            while ((line = reader.ReadLine()) != null) {
                if (line.Length == 0) continue;
                if (!Regex.IsMatch(line, @"^[0-9A-F]{64}  [A-Za-z0-9_ +.-][A-Za-z0-9_ ./+-]+$") || line.Contains(".."))
                    throw new InvalidDataException("Invalid release contents.");
                files.Add(line.Substring(66),line.Substring(0,64));
            }
        }
        // Minimum excludes the optional bank thumbnail and the setup-only Play.exe entry.
        if (files.Count < 700 || !files.ContainsKey("Sperm Bank/Local/scene.bin") || !files.ContainsKey("Sperm Bank/mod/register.gd") ||
            !files.ContainsKey("Cash Run/mod/register.gd") || !files.ContainsKey("Play Cash Run.cmd") ||
            !files.ContainsKey("Intruder Maps/mod/recovery.gd") || !files.ContainsKey("Intruder Maps/mod/workshop.gd") || !files.ContainsKey("Intruder Maps/mod/register.gd") || !files.ContainsKey("Intruder Maps/maps.json"))
            throw new InvalidDataException("Incomplete release.");
        foreach (string required in new[] {Builder, Wardrobe, "Double Stitch/README.md", "Double Stitch/mod/fabric/colors.json",
                                           FieldKit, "Field Kit/README.md", "images/Field-Kit-Ammo.png", "images/Match-Rules.png","images/Night-Armory.png","images/Night-Flashlight.png","images/Night-Vision.png"})
            if (!files.ContainsKey(required)) throw new InvalidDataException("Missing " + required + ".");
        foreach (string file in new[] {"collection.gd","headgear.gd","millinery.gd","incognito.gd","picker.gd","mascots.gd","novelty.gd",
                                      "spinner.gd","sweets.gd","lollipop.gd","lollipop.tscn","candy_icon.gd"})
            if (!files.ContainsKey("Double Stitch/mod/" + file))
                throw new InvalidDataException("Missing wardrobe file " + file + ".");
        foreach (string file in new[] {"ammo","attachments","catalog","crossbow","desk","fitting","guns","handling","goggles","night","loadouts","shop","sidearms","sounds","resupply","startup"})
            if (!files.ContainsKey("Field Kit/Armory/" + file + ".gd"))
                throw new InvalidDataException("Missing Field Kit script " + file + ".gd.");
        foreach (string icon in new[] {"argus","atlas","bison","cobalt","hush","jackal","kestrel","lynx",
                                      "pike","rook","sable","swift","talon","warden","regent","vector","falcon","claw"}) {
            if (!files.ContainsKey("Field Kit/Armory/icons/" + icon + ".png"))
                throw new InvalidDataException("Missing Field Kit icon " + icon + ".png.");
            if (icon != "cobalt" && icon != "talon" &&
                !files.ContainsKey("Field Kit/Armory/icons/magazine_fk_" + icon + ".png"))
                throw new InvalidDataException("Missing Field Kit ammunition icon for " + icon + ".");
            if (icon != "cobalt" && icon != "talon" &&
                !files.ContainsKey("Field Kit/Armory/reports/" + icon + ".wav"))
                throw new InvalidDataException("Missing shot sound for " + icon + ".");
        }
        foreach (string voice in new[] {"aks","mp","kestrel","lynx","swift"})
            if (!files.ContainsKey("Field Kit/Armory/reports/" + voice + "_can.wav"))
                throw new InvalidDataException("Missing suppressed sound for " + voice + ".");
        foreach (string gear in new[] {"dot","prism","laser","vertical","angled","wrap","pad","cheek","well","brake","can","nvg","light"})
            if (!files.ContainsKey("Field Kit/Armory/icons/" + gear + ".png"))
                throw new InvalidDataException("Missing Field Kit equipment icon " + gear + ".png.");
        foreach (string file in new[] {"register.gd","round_gear.gd","setup_weapons.gd","team_spawns.gd","intruder_starts.gd","vip_spawns.gd",
                                      "spawn_spacing.gd","spread_starts.gd","arena_spawns.gd","arena_spawns.tscn",
                                      "undercover_spawns.gd","undercover_spawns.tscn","hostage_spawns.gd","hostage_spawns.tscn",
                                      "tdm_spawns.gd","tdm_spawns.tscn","freeplay_spawns.gd","freeplay_spawns.tscn",
                                      "rules_menu.gd","match_rules.gd","rule_spawner.gd","freeplay.gd",
                                      "vip_spawns.tscn","sites.gd","defusal.gd","defusal_hud.gd","defusal.tscn",
                                      "gun_game.gd","gun_hud.gd","gun_game.tscn"})
            if (!files.ContainsKey("Game Modes/mod/" + file))
                throw new InvalidDataException("Missing mode file " + file + ".");
        foreach (string id in new[] {"mountainside","riverside","cliffside","headquarters","tutorial","cleanlevel3","tower","saloon","house","professional","trainheist","gas"})
            foreach (string file in new[] {"scene.bin","scene.json","mission.json","ladders.json","zips.json","thumbnail.png"})
                if (!files.ContainsKey("Intruder Maps/Maps/" + id + "/" + file))
                    throw new InvalidDataException("Incomplete map " + id + ".");
        return files;
    }
    // GitHub's source archives ship these four oversized scenes as gzip files.
    // The player packages also keep the compressed copies for offline repairs.
    internal static string SceneArchive(string name) {
        foreach (string id in new[] {"gas","house","saloon","tower"})
            if (name == "Intruder Maps/Maps/" + id + "/scene.bin")
                return "installer/scenes/" + id + ".bin.gz";
        return null;
    }

    internal static string PayloadPath(string dir, string name) {
        string path = Path.Combine(dir,name);
        for (var part = new DirectoryInfo(Path.GetDirectoryName(path)); part != null &&
             !String.Equals(part.FullName,dir,StringComparison.OrdinalIgnoreCase); part = part.Parent)
            if (part.Exists) Regular(part.FullName);
        return path;
    }

    static void RestoreScene(string dir, string name, string target, string archive,
                             Dictionary<string,string> files, Action<string> status) {
        string source = PayloadPath(dir,archive);
        string compressedHash;
        if (!files.TryGetValue(archive,out compressedHash) || !Valid(source,compressedHash))
            throw new IOException("Cannot restore " + name + ". Missing or changed " + archive +
                ". Extract the full " + Version + " ZIP in a new folder or run the setup EXE.");
        bool keepOriginal = File.Exists(target);
        string parent = Path.GetDirectoryName(target);
        string temp = Path.Combine(parent,".restore-" + Guid.NewGuid().ToString("N") + ".tmp");
        status("Restoring " + name + "...");
        using (var input = File.OpenRead(source))
        using (var gzip = new GZipStream(input,CompressionMode.Decompress)) {
            bool owned = false;
            try {
                using (var output = new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                    owned = true;
                    gzip.CopyTo(output);
                }
                if (!Valid(temp,files[name]))
                    throw new InvalidDataException("Restored map failed verification for " + name + ".");
                if (keepOriginal) {
                    Regular(target);
                    string backup = target + "." + Guid.NewGuid().ToString("N") + ".bak";
                    File.Replace(temp,target,backup);
                    status("Saved the previous file as " + Path.GetFileName(backup));
                } else {
                    File.Move(temp,target);
                }
                owned = false;
            } finally {
                if (owned) File.Delete(temp);
            }
        }
    }

    static void CheckFiles(string dir, Dictionary<string,string> files, Action<string> status) {
        Regular(dir);
        foreach (var pair in files) {
            string path = PayloadPath(dir,pair.Key);
            if (Valid(path,pair.Value)) continue;
            string archive = SceneArchive(pair.Key);
            if (archive != null && Directory.Exists(Path.GetDirectoryName(path))) {
                RestoreScene(dir,pair.Key,path,archive,files,status);
                if (Valid(path,pair.Value)) continue;
            }
            throw new IOException("Missing or changed " + pair.Key + ". Extract the complete " +
                Version + " ZIP into a fresh folder or move this pack aside and rerun the launcher.");
        }
    }
#if SETUP
    static void Unpack(Dictionary<string,string> files, Action<string> status) {
        string parent = Path.GetDirectoryName(Root);
        Directory.CreateDirectory(parent);
        Regular(parent);
        string temp = Path.Combine(parent, ".staging-" + Path.GetRandomFileName());
        if (Directory.Exists(temp)) throw new IOException("Staging folder already exists.");
        Directory.CreateDirectory(temp);
        Regular(temp);
        try {
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            using (var zip = new ZipArchive(Resource("bundle"),ZipArchiveMode.Read)) {
                string prefix = Title + "/";
                foreach (var item in zip.Entries) {
                    if (!item.FullName.StartsWith(prefix,StringComparison.Ordinal))
                        throw new InvalidDataException("Unexpected package folder.");
                    string name = item.FullName.Substring(prefix.Length);
                    if (!files.ContainsKey(name) || !seen.Add(name))
                        throw new InvalidDataException("Unexpected package file.");
                    string path = Path.Combine(temp,name);
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    item.ExtractToFile(path);
                }
            }
            CheckFiles(temp,files,status);
            Directory.Move(temp,Root);
        } finally {
            if (Directory.Exists(temp)) Directory.Delete(temp,true);
        }
    }

#endif
    internal static void Shortcut(string pack,string version) {
        CheckDestination(Desktop);
        Directory.CreateDirectory(Desktop);
        string path = Path.Combine(Desktop,Title + " " + version + ".lnk");
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        dynamic link = shell.CreateShortcut(path);
        string target = Path.Combine(pack, "Play Cash Run.cmd");
        if (File.Exists(path)) {
            Regular(path);
            if (!String.Equals((string)link.TargetPath, target, StringComparison.OrdinalIgnoreCase))
                throw new IOException("A different shortcut already uses this name. Clear the shortcut option or rename it.");
        }
        link.TargetPath = target;
        link.Arguments = "";
        link.WorkingDirectory = pack;
        link.Description = "Open Standard Procedures with Field Kit, Double Stitch, four modes and 13 maps.";
        link.Save();
    }

    // Keep the new accessory IDs out of older releases that cannot load them.
    internal const string ProfileName = "Standard Procedures - Cash Run Map Pack 1.13 Workshop";
    internal const string BuilderName = "SP Double Stitch Builder";
    internal static string ShortcutPath { get { return Path.Combine(Desktop, Title + " " + ActiveVersion + ".lnk"); } }
    internal static string DataPath(string profile) {
        var roaming = Environment.GetEnvironmentVariable("APPDATA");
        if (String.IsNullOrEmpty(roaming) || !Path.IsPathRooted(roaming))
            roaming = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        return Path.Combine(roaming,"Godot","app_userdata",profile);
    }
    internal static string GamePath { get { return Path.Combine(Root, "Game"); } }
    static void NewText(string path, string value) {
        using (var f = new FileStream(path,FileMode.CreateNew,FileAccess.Write,FileShare.None))
        using (var w = new StreamWriter(f,Utf8)) w.Write(value);
    }

    static void CheckGame(string path, bool patched) {
        Regular(path);
        foreach (string file in Directory.GetFileSystemEntries(path)) {
            Regular(file);
            string name = Path.GetFileName(file);
            if (Directory.Exists(file) || (name != "override.cfg" && !GameFiles.ContainsKey(name)))
                throw new IOException("Unexpected item in the private game copy. Check " + file);
        }
        foreach (var pair in GameFiles) {
            string digest = patched && pair.Key == PackName ? PatchedPack : pair.Value;
            if (!Valid(Path.Combine(path,pair.Key),digest))
                throw new IOException("Missing or changed private copy of " + pair.Key + ". Move the mod's Game folder aside and try again.");
        }
    }

    // The builder reads the unmodified PCK and emits one fixed directory
    // entry plus one replacement script. Only a newly created local file is
    // written, even if something changes a link while the helper is running.
    static void ApplyWardrobePatch(string stage) {
        const int directoryOffset = 320778140;
        const int entryLength = 32;
        string patch = Path.Combine(stage,"lookup.patch");
        string bundle = Path.Combine(stage,PackName);
        string output = Path.Combine(stage,"prepared.part");
        Regular(stage);
        if (!File.Exists(patch)) throw new IOException("The wardrobe builder produced no patch. Check " + stage);
        Regular(patch);
        if (new FileInfo(patch).Length != 49516)
            throw new InvalidDataException("Unexpected wardrobe patch size.");
        byte[] data = File.ReadAllBytes(patch);
        using (var hash = SHA256.Create())
            if (BitConverter.ToString(hash.ComputeHash(data)).Replace("-","") != PatchDigest)
                throw new InvalidDataException("Unexpected wardrobe patch. Check " + stage);
        if (!Valid(bundle,GameFiles[PackName]))
            throw new InvalidDataException("The private game pack changed during wardrobe preparation.");
        using (var source = File.OpenRead(bundle))
        using (var target = new FileStream(output,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
            source.CopyTo(target);
            target.Write(data,entryLength,data.Length-entryLength);
            target.Position = directoryOffset;
            target.Write(data,0,entryLength);
        }
        if (!Valid(output,PatchedPack))
            throw new InvalidDataException("The locally prepared wardrobe failed verification. Check " + stage);
        File.Replace(output,bundle,null);
        File.Delete(patch);
    }

    static void BuildGame(string config) {
        // prepare.gd also requires the exact SPDoubleStitch/Stage-* layout.
        // Keep it under this release, separate from any standalone installation.
        string parent = Path.Combine(Root,"SPDoubleStitch");
        CheckDestination(parent);
        bool createdParent = !Directory.Exists(parent);
        Directory.CreateDirectory(parent);
        Regular(parent);
        // Keep room for the long GodotSteam DLL name on legacy Windows paths.
        string stage = Path.Combine(parent,"Stage-" + Path.GetFileNameWithoutExtension(Path.GetRandomFileName()));
        if (Directory.Exists(stage)) throw new IOException("Staging folder already exists.");
        Directory.CreateDirectory(stage);
        Regular(stage);
        foreach (string name in GameFiles.Keys)
            File.Copy(Path.Combine(Source,name),Path.Combine(stage,name),false);
        CheckGame(stage,false);
        string cfg = Path.Combine(stage,"override.cfg");
        string builderPath = Path.Combine(Root,Builder).Replace('\\','/');
        NewText(cfg,String.Join("\r\n",new[] {
            "[application]", "config/name=\"" + BuilderName + "\"",
            "[autoload]", "StitchBuilder=\"*" + builderPath + "\"", ""
        }));
        string log = Path.Combine(stage,"prepare.log");
        var info = new ProcessStartInfo(Path.Combine(stage,GameExe),
            "--headless --audio-driver Dummy --log-file prepare.log --quit-after 2") {
            WorkingDirectory = stage, UseShellExecute = false, CreateNoWindow = true,
            WindowStyle = ProcessWindowStyle.Hidden
        };
        using (var child = Process.Start(info)) {
            if (child == null) throw new IOException("The wardrobe builder did not start.");
            if (!child.WaitForExit(90000)) {
                child.Kill();
                throw new IOException("Wardrobe preparation timed out. Check " + log);
            }
            if (child.ExitCode != 0)
                throw new IOException("Wardrobe preparation failed (" + child.ExitCode + "). Check " + log);
        }
        Regular(parent);
        ApplyWardrobePatch(stage);
        if (File.Exists(log)) {
            Regular(log);
            File.Delete(log);
        }
        Regular(cfg);
        File.Delete(cfg);
        NewText(cfg,config);
        CheckGame(stage,true);
        // A failed or interrupted run cannot be mistaken for a ready game.
        Directory.Move(stage,GamePath);
        if (createdParent && Directory.GetFileSystemEntries(parent).Length == 0)
            Directory.Delete(parent,false);
    }

    static void PrepareGame(Action<string> status) {
        string cfg = Path.Combine(GamePath,"override.cfg");
        string normalized = Path.GetFullPath(Root).TrimEnd('\\').Replace('\\','/');
        string config = String.Join("\r\n", new[] {
            Marker, "[application]", "run/flush_stdout_on_print=true",
            "config/name=\"" + ProfileName + "\"",
            "[input_devices]", "compatibility/windows/disable_raw_event_bulk_processing=true",
            "[autoload]",
            "BankRaid=\"*" + normalized + "/Sperm Bank/mod/register.gd\"",
            "CashRun=\"*" + normalized + "/Cash Run/mod/register.gd\"",
            "MapPack=\"*" + normalized + "/Intruder Maps/mod/register.gd\"",
            "GameModes=\"*" + normalized + "/Game Modes/mod/register.gd\"",
            "DoubleStitch=\"*" + normalized + "/" + Wardrobe + "\"",
            "FieldKit=\"*" + normalized + "/" + FieldKit + "\"", ""
        });
        if (!Directory.Exists(GamePath)) {
            status("Preparing Double Stitch in a private copy of the game...");
            BuildGame(config);
            return;
        }
        status("Verifying the prepared game and wardrobe...");
        CheckGame(GamePath,true);
        if (!File.Exists(cfg)) throw new IOException("The Game folder is already in use. Extract into a new folder.");
        using (var r = File.OpenText(cfg))
            if (r.ReadLine() != Marker) throw new IOException("Unrecognized Game folder. Choose a clean folder.");
        if (File.ReadAllText(cfg) != config) {
            string temp = Path.Combine(Root,"settings-" + Guid.NewGuid().ToString("N") + ".tmp");
            NewText(temp,config);
            File.Replace(temp,cfg,null);
        }
    }

    internal static void Prepare(bool shortcut, Action<string> status) {
        if (!HasGame(Source)) throw new IOException("Choose the Steam folder containing Standard_Procedures.exe.");
        Source = Path.GetFullPath(Source);
        CheckDestination(Root);
        // A separate installation can be prepared without touching an active
        // copy. Launch still requires all other game windows to be closed.
        foreach (Process game in Process.GetProcessesByName("Standard_Procedures")) {
            using (game) {
                if (String.Equals(game.MainModule.FileName,Path.Combine(GamePath,GameExe),
                                  StringComparison.OrdinalIgnoreCase))
                    throw new IOException("Close this copy of Standard Procedures before continuing.");
            }
        }
        status("Checking your Steam files...");
        foreach (var pair in GameFiles)
            if (!Valid(Path.Combine(Source,pair.Key),pair.Value))
                throw new IOException("Check " + pair.Key + ". This release needs the original Windows Steam build 27664263 (1.0.8).");
        status("Checking Field Kit, Double Stitch, four modes and 13 maps...");
        var files = Manifest();
#if SETUP
        if (!Directory.Exists(Root)) Unpack(files,status);
        else CheckFiles(Root,files,status);
#else
        CheckFiles(Root,files,status);
#endif
        PrepareGame(status);
#if SETUP
        if (shortcut) Shortcut(Root,Version);
#endif
        Result = 0;
        Ready = true;
    }

    internal static void Launch() {
        if (!Ready) throw new InvalidOperationException("Verify the installation first.");
        if (Process.GetProcessesByName("Standard_Procedures").Length != 0)
            throw new IOException("Close Standard Procedures and try again.");
        if (Process.GetProcessesByName("steam").Length == 0)
            throw new IOException("Start Steam and sign in before you play.");
        var psi = new ProcessStartInfo(Path.Combine(GamePath, GameExe));
        psi.WorkingDirectory = GamePath;
        psi.UseShellExecute = false;
        using (var process = Process.Start(psi)) {
            if (process == null) throw new IOException("The game did not start.");
        }
    }
    [STAThread]
    public static int Main(string[] args) {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        bool check = false, skipShortcut = false, filesOnly = false, inspect=false, apply=false;
        string reuse=null;
        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        Desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        try {
            for (int i=0;i<args.Length;i++) {
                switch (args[i]) {
                case "--current": PackUpdate.CurrentOnly=true; break;
                case "--reuse": reuse=Path.GetFullPath(args[++i]); break;
                case "--check-updates": inspect=true; break;
                case "--apply-update": apply=true; break;
                case "--files": filesOnly = true; break;
                case "--game-dir": Source = Path.GetFullPath(args[++i]); break;
                case "--test-root":
                    var testDir = TestRoot = Path.GetFullPath(args[++i]);
                    Test = true;
                    local = Path.Combine(testDir,"Local");
                    Desktop = Path.Combine(testDir,"Desktop");
                    break;
                case "--prepare-only": check = true; break;
                case "--no-shortcut": skipShortcut = true; break;
                default: throw new ArgumentException("Unexpected option " + args[i]);
                }
            }
            if (String.IsNullOrWhiteSpace(local) || !Path.IsPathRooted(local))
                throw new IOException("Windows local app data is unavailable.");
#if SETUP
            bool setup=true;
#else
            bool setup=false;
#endif
            PackUpdate.Configure(local,Home.TrimEnd('\\'),setup,reuse);
            if (Source == null) {
                try { Source = FindSteamGame(); } catch { Source = ""; }
            }
            if(inspect || apply) {
                if(check || filesOnly || (inspect && apply)) throw new IOException("Choose one launcher action.");
                var plan=PackUpdate.Check(Console.WriteLine);
                if(plan==null) {Console.WriteLine("No newer version available."); return 0;}
                Console.WriteLine("v{0} | {1} reused | {2} download bytes | {3} full archive bytes",
                    plan.Index.Version,plan.Reused,plan.Bytes,plan.Index.ArchiveSize);
                if(apply) plan.Apply(!skipShortcut,Console.WriteLine);
                return 0;
            }
            if(check && PackUpdate.Online) throw new IOException("Use Cash-Run-Launcher.exe to install the pack or extract the complete ZIP.");
            if(!check && !filesOnly && !PackUpdate.CurrentOnly && PackUpdate.Forward()) return 0;
            if (filesOnly) {
                Application.Run(new FileLocations(File.Exists(ShortcutPath)));
                return 0;
            }
            if (check) {
                Prepare(!skipShortcut && Test,delegate(string s) {Console.WriteLine(s);});
            } else {
                Application.Run(new Window(!skipShortcut));
                return 0;
            }
            return Result;
        } catch (Exception ex) {
            if (check || inspect || apply) Console.Error.WriteLine(ex.Message);
            else MessageBox.Show(ex.Message,Title,MessageBoxButtons.OK,MessageBoxIcon.Error);
            return 1;
        }
    }
}
