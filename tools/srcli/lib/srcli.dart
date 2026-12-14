/// 源插件工具链 `srcli` 的库入口（命令实现都在这，`bin/` 只是薄壳）。
library;

export 'src/cli.dart' show runCli, kUsage;
export 'src/commands/lint_command.dart'
    show kForbiddenApis, kRequiredMethods, lintMainJs, lintPlugin;
export 'src/commands/new_command.dart' show NewOptions, runNew;
export 'src/commands/pack_command.dart'
    show PackOptions, PackOutcome, kIndexUrlPrefix, runPack;
export 'src/commands/smoke_command.dart'
    show
        SmokeBackend,
        SmokeOptions,
        SmokeRow,
        kSmokeDeps,
        kSmokeFaults,
        kSmokeKinds,
        kSmokeMethods,
        runSmoke;
export 'src/crc32.dart' show crc32;
export 'src/manifest_io.dart'
    show ManifestLoad, kPlaceholderHost, loadManifest, manifestPath;
export 'src/plugin_template.dart'
    show buildMainJs, buildReadme, buildSourceJson;
export 'src/report.dart' show Issue, Report, Severity, SrExitCode;
export 'src/sha256.dart' show Sha256;
export 'src/util.dart'
    show
        basename,
        displayPath,
        findRepoRoot,
        joinPath,
        lineFromOffset,
        lineOfJsonField,
        listEmptyDirs,
        listFiles,
        trimTrailingSlash;
export 'src/zip_writer.dart' show ZipEntry, buildZip;
