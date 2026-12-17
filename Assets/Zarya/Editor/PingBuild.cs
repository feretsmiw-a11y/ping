#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

public static class PingBuild
{
    public static void BuildWindows()
    {
        ArenaProjectSetup.CreateOrRepairScene();

        PlayerSettings.companyName = "PING Studio";
        PlayerSettings.productName = "PING";
        PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Standalone, "studio.ping.arena");
        PlayerSettings.defaultScreenWidth = 1600;
        PlayerSettings.defaultScreenHeight = 900;
        PlayerSettings.fullScreenMode = FullScreenMode.Windowed;

        var outputPath = Path.GetFullPath(Path.Combine("build", "Windows", "PING.exe"));
        Directory.CreateDirectory(Path.GetDirectoryName(outputPath));
        var options = new BuildPlayerOptions
        {
            scenes = new[] { "Assets/Scenes/ZaryaArena.unity" },
            locationPathName = outputPath,
            target = BuildTarget.StandaloneWindows64,
            options = BuildOptions.None
        };

        var report = BuildPipeline.BuildPlayer(options);
        if (report.summary.result != BuildResult.Succeeded)
            throw new System.Exception($"PING Windows build failed: {report.summary.result}; errors: {report.summary.totalErrors}");

        Debug.Log($"PING Windows build succeeded: {report.summary.totalSize} bytes at {outputPath}");
    }
}
#endif
