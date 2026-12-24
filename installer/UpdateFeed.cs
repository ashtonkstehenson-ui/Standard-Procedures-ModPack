using System;
using System.Globalization;
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;

// Read-only, anonymous access to this repository's stable GitHub release.
// Index authentication and per-file verification belong to the installer.
internal sealed class UpdateFeed {
    const string LatestUrl = "https://api.github.com/repositories/1506421094/releases/latest";
    const string AssetsUrl = "https://github.com/hoecakes/Standard-Procedures-ModPack/releases/download/";
    const int MaxMetadata = 2 * 1024 * 1024;
    const int MaxIndex = 4 * 1024 * 1024;
    internal string Version;
    internal long ArchiveBytes;
    internal string ArchiveHash;
    Asset index;
    Uri archive, cached;
    DateTime refresh;

    sealed class Release {
        public string tag_name { get; set; }
        public bool? draft { get; set; }
        public bool? prerelease { get; set; }
        public Asset[] assets { get; set; }
    }
    sealed class Asset {
        public string name { get; set; }
        public long size { get; set; }
        public string state { get; set; }
        public string digest { get; set; }
        public string browser_download_url { get; set; }
        internal string Hash() {
            if (String.IsNullOrEmpty(digest)) return null;
            if (digest.Length != 71 || !digest.StartsWith("sha256:",StringComparison.Ordinal) ||
                    !System.Text.RegularExpressions.Regex.IsMatch(digest.Substring(7), @"\A[0-9a-fA-F]{64}\z"))
                throw new InvalidDataException("Invalid GitHub checksum.");
            return digest.Substring(7).ToUpperInvariant();
        }
    }

    static bool IsGithub(Uri uri) {
        if (uri == null || !uri.IsAbsoluteUri || uri.Scheme != "https" || !uri.IsDefaultPort ||
            uri.UserInfo.Length != 0 || uri.Fragment.Length != 0) return false;
        switch (uri.Host) {
            case "api.github.com":
            case "github.com":
            case "release-assets.githubusercontent.com":
            case "objects.githubusercontent.com": return true;
            default: return false;
        }
    }

    static HttpWebResponse Open(Uri uri, int timeout, long start, long count) {
        // Follow redirects explicitly. Never persist signed CDN URLs or include
        // them in diagnostics. Re-apply the exact range on every redirect.
        for (int hop = 0; hop < 5 && IsGithub(uri); hop++) {
            var req = (HttpWebRequest)WebRequest.Create(uri);
            req.UserAgent = "Standard-Procedures-ModPack-Updater";
            req.AllowAutoRedirect = false;
            req.Timeout = req.ReadWriteTimeout = timeout;
            req.Headers[HttpRequestHeader.AcceptEncoding] = "identity";
            req.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.BypassCache);
            if (count > 0) req.AddRange(start, start + count - 1);
            HttpWebResponse response;
            try { response = (HttpWebResponse)req.GetResponse(); }
            catch (WebException ex) {
                using (var failure = ex.Response as HttpWebResponse) {
                    int status = failure == null ? 0 : (int)failure.StatusCode;
                    if (status == 403 || status == 429)
                        throw new IOException("GitHub is limiting requests. Try again later.");
                    if (status == 404) throw new IOException("This update is unavailable on GitHub.");
                    throw new IOException("Could not connect to GitHub. Check your connection and try again.");
                }
            }
            int code = (int)response.StatusCode;
            if (code == 301 || code == 302 || code == 303 || code == 307 || code == 308) {
                string next = response.Headers[HttpResponseHeader.Location];
                response.Dispose();
                if (!Uri.TryCreate(next, UriKind.Absolute, out uri)) break;
                continue;
            }
            if (code != (count > 0 ? 206 : 200) ||
                (!String.IsNullOrEmpty(response.ContentEncoding) && response.ContentEncoding != "identity")) {
                req.Abort();
                response.Dispose();
                throw new InvalidDataException(count > 0 ?
                    "The server did not support partial downloads. The full pack was not downloaded." :
                    "Unexpected response from GitHub.");
            }
            return response;
        }
        throw new InvalidDataException("Invalid GitHub download redirect.");
    }

    static byte[] ReadSmall(Uri uri, int limit, int timeout) {
        using (var response = Open(uri, timeout, 0, 0))
        using (var input = response.GetResponseStream())
        using (var output = new MemoryStream()) {
            if (response.ContentLength > limit) throw new InvalidDataException("Oversized GitHub response.");
            byte[] buffer = new byte[16384];
            int n;
            while ((n = input.Read(buffer,0,buffer.Length)) > 0) {
                if (output.Length + n > limit) throw new InvalidDataException("Oversized GitHub response.");
                output.Write(buffer,0,n);
            }
            return output.ToArray();
        }
    }

    internal static UpdateFeed Latest() {
        var json = Encoding.UTF8.GetString(ReadSmall(new Uri(LatestUrl), MaxMetadata, 6000));
        Release release;
        try { release = new JavaScriptSerializer { MaxJsonLength = MaxMetadata }.Deserialize<Release>(json); }
        catch (Exception) { throw new InvalidDataException("Invalid GitHub release information."); }
        System.Version version;
        if (release == null || release.draft != false || release.prerelease != false ||
            release.assets == null || String.IsNullOrEmpty(release.tag_name) ||
            !System.Version.TryParse(release.tag_name.Substring(1), out version) ||
            version.Build < 0 || version.Revision >= 0 || release.tag_name != "v" + version.ToString())
            throw new InvalidDataException("No stable ModPack release found.");
        var result = new UpdateFeed { Version = version.ToString() };
        var stem = "Cash-Run-Map-Pack-" + result.Version;
        foreach (var item in release.assets) {
            if (item == null || (item.name != stem + ".zip" && item.name != stem + ".update")) continue;
            if (item.state != "uploaded" || item.size <= 0 ||
                item.browser_download_url != AssetsUrl + release.tag_name + "/" + item.name)
                throw new InvalidDataException("Invalid GitHub update asset.");
            if (item.name == stem + ".zip") {
                if (result.archive != null) throw new InvalidDataException("Duplicate GitHub archive.");
                result.ArchiveBytes = item.size;
                result.ArchiveHash = item.Hash();
                result.archive = new Uri(item.browser_download_url);
            } else {
                if (result.index != null || item.size > MaxIndex)
                    throw new InvalidDataException("Invalid GitHub update index.");
                result.index = item;
            }
        }
        if (result.archive == null) throw new InvalidDataException("The GitHub release has no player ZIP.");
        return result;
    }

    internal byte[] ReadIndex() {
        if (index == null) throw new IOException("This release has no update index. Use the full installer.");
        byte[] data = ReadSmall(new Uri(index.browser_download_url), (int)index.size, 12000);
        string expected = index.Hash();
        using (var sha = SHA256.Create()) {
            if (data.Length != index.size || (expected != null &&
                BitConverter.ToString(sha.ComputeHash(data)).Replace("-","") != expected))
                throw new InvalidDataException("The GitHub update index failed verification.");
        }
        return data;
    }

    static void CopyExact(Stream input, Stream output, long count, Action<long> transferred) {
        byte[] buffer = new byte[65536];
        while (count > 0) {
            int n = input.Read(buffer,0,(int)Math.Min(buffer.Length,count));
            if (n == 0) throw new EndOfStreamException("The GitHub download was interrupted.");
            output.Write(buffer,0,n);
            count -= n;
            if (transferred != null) transferred(n);
        }
    }

    // The caller explicitly selects a fresh install and verifies the signed ZIP hash.
    // Never fall back to a full transfer when a partial request fails.
    internal void CopyFull(Stream output, Action<long> transferred) {
        using (var response = Open(archive, 30000, 0, 0)) {
            if (ArchiveBytes <= 0 || response.ContentLength != ArchiveBytes ||
                response.Headers[HttpResponseHeader.ContentRange] != null)
                throw new InvalidDataException("Unexpected GitHub archive size or response.");
            using (var input = response.GetResponseStream())
                CopyExact(input, output, ArchiveBytes, transferred);
        }
    }

    internal void CopyRange(long start, long count, Stream output, Action<long> transferred) {
        if (start < 0 || count <= 0 || count >= ArchiveBytes || start > ArchiveBytes - count)
            throw new ArgumentOutOfRangeException("count", "Invalid archive byte range.");
        Uri url = cached != null && DateTime.UtcNow < refresh ? cached : archive;
        using (var response = Open(url, 30000, start, count)) {
            string wanted = String.Format(CultureInfo.InvariantCulture,"bytes {0}-{1}/{2}",
                                          start, start + count - 1, ArchiveBytes);
            if (!String.Equals(response.Headers[HttpResponseHeader.ContentRange],wanted,StringComparison.OrdinalIgnoreCase)
                 || response.ContentLength != count) throw new InvalidDataException("Unexpected GitHub byte range.");
            if (url == archive) {
                cached = response.ResponseUri;
                refresh = DateTime.UtcNow.AddMinutes(10);
            }
            using (var input = response.GetResponseStream())
                CopyExact(input, output, count, transferred);
        }
    }
}
