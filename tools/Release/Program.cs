using System.Diagnostics;
using System.Formats.Tar;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

Console.OutputEncoding = Encoding.UTF8;

var root = Path.GetFullPath(Assembly.GetExecutingAssembly().GetCustomAttributes<AssemblyMetadataAttribute>().First(one => one.Key == "WorkspaceRoot").Value!.Replace('\\', '/'));
var output = Path.Combine(root, "out", "release", "Kunigo", "Server");
var programs = new[] { "Kunigo", "Kunigo.MailJob", "Kunigo.EdgeJob" };
var version = Regex.Match(File.ReadAllText(Path.Combine(root, "database/Postgres/version.sql")), @"\\set version '([0-9.]+)'").Groups[1].Value;
var newest = Regex.Match(File.ReadAllText(Path.Combine(root, "products/Kunigo/CHANGELOG.md")), "^## (.+?)\r?$", RegexOptions.Multiline).Groups[1].Value;

if (newest != version)
{
    return Stop($"products/Kunigo/CHANGELOG.md 最上面是 {newest}，database/Postgres/version.sql 是 {version}，兩個要一樣");
}

if (Directory.Exists(output))
{
    Directory.Delete(output, true);
}

foreach (var program in programs)
{
    Console.WriteLine($"建 {program}");
    using var publish = Process.Start(new ProcessStartInfo("dotnet", ["publish", Path.Combine(root, "src", program), "-c", "Release", "-o", Path.Combine(output, "bin", program), "-p:RestoreLockedMode=true", "--nologo", "-v", "q"]) { WorkingDirectory = root })!;
    await publish.WaitForExitAsync();
    if (publish.ExitCode != 0)
    {
        return Stop($"{program} 建不起來，原因寫在上面");
    }

    Copy($"products/{program}/Server/settings.example.json", $"settings/{program}/settings.example.json");
}

foreach (var name in new[] { "README.md", "LICENSE", "NOTICE" })
{
    Copy(name, name);
}

Copy("products/Kunigo/CHANGELOG.md", "CHANGELOG.md");
CopyFolder("deploy/Server", string.Empty);
CopyFolder("database/Postgres", "database/Postgres");

var notice = File.ReadAllText(Path.Combine(root, "NOTICE"));
foreach (var package in programs.SelectMany(Packages).Distinct().OrderBy(one => one.name, StringComparer.Ordinal))
{
    if (!Regex.IsMatch(notice, $@"(?m)^- {Regex.Escape(package.name)}(\s|$)"))
    {
        return Stop($"NOTICE 沒有寫 {package.name} 的授權，補上再執行一次");
    }

    foreach (var file in Directory.EnumerateFiles(package.folder).Where(path => Regex.IsMatch(Path.GetFileName(path), "(?i)^(license|third-?party-?notices)")))
    {
        Directory.CreateDirectory(Path.Combine(output, "licenses", package.name));
        File.Copy(file, Path.Combine(output, "licenses", package.name, Path.GetFileName(file)), true);
    }
}

Console.WriteLine("包起來");
var install = Pack($"Kunigo-{version}.tar.gz", Files(output).Select(path => (path, $"Kunigo/{Relative(output, path)}")));
var build = Pack($"Kunigo-{version}-build.tar.gz", Files(Path.Combine(root, "packages")).Concat(Files(Path.Combine(root, "src/Kunigo/Vector")).Where(path => Regex.IsMatch(path, @"\.(onnx|onnx_data|model)$"))).Select(path => (path, Relative(root, path))));

Console.WriteLine($"""

    {version} 建好了：
    {output}
    {install}
    {build}
    """);

return 0;

int Stop(string reason)
{
    Console.WriteLine($"沒有建：{reason}");

    return 1;
}

void Copy(string from, string to)
{
    var target = Path.Combine(output, to);
    Directory.CreateDirectory(Path.GetDirectoryName(target)!);
    File.Copy(Path.Combine(root, from), target, true);
}

void CopyFolder(string from, string to)
{
    foreach (var path in Files(Path.Combine(root, from)))
    {
        Copy(Relative(root, path), Path.Combine(to, Relative(Path.Combine(root, from), path)));
    }
}

IEnumerable<string> Files(string folder) => Directory.EnumerateFiles(folder, "*", SearchOption.AllDirectories).Order(StringComparer.Ordinal);

string Relative(string folder, string path) => Path.GetRelativePath(folder, path).Replace('\\', '/');

IEnumerable<(string name, string folder)> Packages(string program)
{
    using var file = JsonDocument.Parse(File.ReadAllText(Path.Combine(output, "bin", program, $"{program}.deps.json")));

    return [.. file.RootElement.GetProperty("libraries").EnumerateObject()
        .Where(one => one.Value.GetProperty("type").GetString() == "package")
        .Select(one => (one.Name.Split('/')[0], Path.Combine(Environment.GetEnvironmentVariable("NUGET_PACKAGES") ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".nuget", "packages"), one.Name.ToLowerInvariant())))];
}

string Pack(string name, IEnumerable<(string path, string entry)> files)
{
    var target = Path.Combine(root, "out", "release", "Kunigo", name);
    using (var zip = new GZipStream(File.Create(target), CompressionLevel.Optimal))
    using (var tar = new TarWriter(zip, TarEntryFormat.Pax))
    {
        var folders = new HashSet<string>();
        foreach (var (path, entry) in files)
        {
            foreach (var folder in Regex.Matches(entry, "/").Select(slash => entry[..(slash.Index + 1)]).Where(folders.Add))
            {
                tar.WriteEntry(new PaxTarEntry(TarEntryType.Directory, folder) { Mode = (UnixFileMode)Convert.ToInt32("755", 8) });
            }

            using var content = File.OpenRead(path);
            tar.WriteEntry(new PaxTarEntry(TarEntryType.RegularFile, entry)
            {
                DataStream = content,
                ModificationTime = File.GetLastWriteTimeUtc(path),
                Mode = (UnixFileMode)Convert.ToInt32("644", 8),
            });
        }
    }

    using var made = File.OpenRead(target);

    return $"{target}（{made.Length / 1024 / 1024} MB，sha256 {Convert.ToHexStringLower(SHA256.HashData(made))}）";
}
