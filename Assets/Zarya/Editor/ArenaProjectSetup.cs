#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

[InitializeOnLoad]
public static class ArenaProjectSetup
{
    private const string ScenePath = "Assets/Scenes/ZaryaArena.unity";
    private static bool scheduled;

    static ArenaProjectSetup()
    {
        if (scheduled) return;
        scheduled = true;
        EditorApplication.delayCall += EnsureScene;
    }

    [MenuItem("PING/Create/Repair Arena Scene")]
    public static void CreateOrRepairScene()
    {
        Directory.CreateDirectory("Assets/Scenes");
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var entry = new GameObject("PING Arena Entry");
        entry.AddComponent<ArenaEntry>();
        EditorSceneManager.SaveScene(scene, ScenePath);
        EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
        PlayerSettings.companyName = "PING Studio";
        PlayerSettings.productName = "PING";
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
        PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Standalone, "studio.ping.arena");
        PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Android, "studio.ping.arena");
        Debug.Log("PING arena scene created. Open Assets/Scenes/ZaryaArena.unity and press Play.");
    }

    private static void EnsureScene()
    {
        if (EditorApplication.isCompiling || EditorApplication.isPlayingOrWillChangePlaymode) return;
        if (!File.Exists(ScenePath)) CreateOrRepairScene();
        else if (EditorBuildSettings.scenes.Length == 0 || EditorBuildSettings.scenes[0].path != ScenePath)
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
    }
}
#endif
