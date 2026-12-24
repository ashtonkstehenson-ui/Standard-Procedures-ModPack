using System;
using System.IO;
using System.IO.Compression;

// Compile with /main:TestPlan and the production update-key resource.
internal static class TestPlan {
    static void Require(bool value, string reason) {
        if (!value) throw new InvalidDataException(reason);
    }

    static void RejectTampering(byte[] original, int offset) {
        var damaged = (byte[])original.Clone();
        damaged[offset] = damaged[offset] == (byte)'A' ? (byte)'B' : (byte)'A';
        try { UpdateIndex.Parse(damaged); }
        catch (InvalidDataException ex) {
            Require(ex.Message.IndexOf("signature", StringComparison.OrdinalIgnoreCase) >= 0,
                    "Did not reject at signature verification.");
            return;
        }
        throw new InvalidDataException("Modified signature or body accepted.");
    }

    // Read just the signed bytes, without access to a ZIP header or to adjacent files.
    static void RestoreRange(string zip, string root, UpdateIndex.Entry entry) {
        byte[] raw;
        using (var archive = File.OpenRead(zip))
        using (var reader = new BinaryReader(archive)) {
            archive.Position = entry.Offset;
            raw = reader.ReadBytes(checked((int)entry.Packed));
        }
        Require(raw.Length == entry.Packed, "Short range.");
        var path = Path.Combine(root,entry.Name);
        using (var src = new MemoryStream(raw,false))
        using (var dst = File.Create(path)) {
            if (entry.Deflated) {
                using (var inflater = new DeflateStream(src,CompressionMode.Decompress))
                    inflater.CopyTo(dst);
            } else src.CopyTo(dst);
        }
        Require(new FileInfo(path).Length == entry.Size && Package.Valid(path,entry.Hash),
                "Range extraction mismatch for " + entry.Name);
        Console.WriteLine("PASS {0} range {1} bytes, {2}",entry.Deflated ? "deflated" : "stored",entry.Packed,entry.Name);
    }

    static void Run(string stem,string version,string temp) {
        var signed = File.ReadAllBytes(stem + ".update");
        var index = UpdateIndex.Parse(signed);
        Require(index.Version == version, "Wrong index version.");
        RejectTampering(signed,0);
        RejectTampering(signed,signed.Length-2);
        Console.WriteLine("PASS signature checked and altered signature and body rejected");
        foreach (var name in new[] {"../escape","x/../y","x\\y","C:/test","x/CON.txt","x//y","Game/x","Updates/x"})
            Require(!UpdateIndex.ValidName(name),"Unsafe path accepted: " + name);

        var zip = stem + ".zip";
        var root = Path.Combine(temp,"previous");
        Require(new FileInfo(zip).Length == index.ArchiveSize && Package.Valid(zip,index.ArchiveHash),
                "Archive differs from signed release.");
        UpdateIndex.Entry deflated = null, stored = null;
        using (var archive = ZipFile.OpenRead(zip)) {
            Require(index.Files.Count == archive.Entries.Count && index.Lookup.Count == index.Files.Count,
                    "ZIP and signed entry counts differ.");
            foreach (var e in index.Files) {
                var item = archive.GetEntry(Package.Title + "/" + e.Name);
                Require(item != null && item.Length == e.Size && item.CompressedLength == e.Packed,
                        "ZIP entry mismatch: " + e.Name);
                var path = Path.Combine(root,e.Name);
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                item.ExtractToFile(path);
                if (e.Packed < 1 || e.Size > 1048576 || e.Packed > 1048576) continue;
                if (e.Deflated && deflated == null) deflated = e;
                if (!e.Deflated && deflated != null && e.Offset-(deflated.Offset+deflated.Packed)>4096 &&
                    (stored == null || stored.Packed>e.Packed)) stored = e;
            }
        }
        Console.WriteLine("PASS {0} signed files match the ZIP",index.Files.Count);
        Require(deflated != null && stored != null,
                "Need two small, separated stored and deflated examples.");

        var plan = new PackUpdate { Index=index, Destination=Path.Combine(temp,"new") };
        PackUpdate.Previous = null;
        plan.Compare(delegate {});
        Require(plan.Whole && plan.Reused==0 && plan.Bytes==index.ArchiveSize,"Fresh install size differs.");
        PackUpdate.Previous = root;
        plan.Compare(delegate {});
        Require(!plan.Whole && plan.Reused==index.Files.Count && plan.Bytes==0 && plan.ReusedBytes==index.Total,
                "Expected all files reused.");
        Console.WriteLine("PASS fresh install, then unchanged install with zero download bytes");

        // A missing file and a same-length edit should request exactly two ranges.
        File.Delete(Path.Combine(root,stored.Name));
        using(var file = File.Open(Path.Combine(root,deflated.Name),FileMode.Open,FileAccess.ReadWrite)) {
            int b = file.ReadByte();
            file.Position = 0;
            file.WriteByte((byte)(b ^ 1));
        }
        plan.Compare(delegate {});
        Require(!plan.Whole && plan.Reused==index.Files.Count-2 && stored.Reuse==null && deflated.Reuse==null &&
                plan.Bytes==stored.Packed+deflated.Packed, "Changed-file download estimate differs.");
        Console.WriteLine("PASS missing and same-size changed files, {0} bytes requested",plan.Bytes);
        RestoreRange(zip,root,stored);
        RestoreRange(zip,root,deflated);
        plan.Compare(delegate {});
        Require(!plan.Whole && plan.Reused==index.Files.Count && plan.Bytes==0, "Repaired files not reused.");
        Console.WriteLine("PASS zero download bytes after range repair");
    }

    static int Main(string[] args) {
        try { Run(args[0],args[1],args[2]); return 0; }
        catch(Exception ex) { Console.Error.WriteLine(ex); return 1; }
    }
}
