using UnityEngine;

public sealed class GameHUD : MonoBehaviour
{
    private ArenaGameManager manager;
    private GUIStyle titleStyle;
    private GUIStyle panelStyle;
    private GUIStyle buttonStyle;

    private void Start()
    {
        manager = ArenaGameManager.Instance;
    }

    private void Update()
    {
        TouchControls.Poll();
    }

    private void OnGUI()
    {
        if (manager == null) manager = ArenaGameManager.Instance;
        if (manager == null) return;
        PrepareStyles();
        DrawStatus();
        if (Application.isMobilePlatform && !manager.IsOver) DrawTouchButtons();
        if (manager.IsOver) DrawEndScreen();
    }

    private void PrepareStyles()
    {
        if (titleStyle != null) return;
        titleStyle = new GUIStyle(GUI.skin.label) { fontSize = Mathf.Clamp(Screen.height / 34, 18, 30), fontStyle = FontStyle.Bold, normal = { textColor = new Color(0.95f, 0.88f, 0.72f) } };
        panelStyle = new GUIStyle(GUI.skin.box) { alignment = TextAnchor.UpperLeft, fontSize = Mathf.Clamp(Screen.height / 65, 12, 18), normal = { textColor = Color.white } };
        buttonStyle = new GUIStyle(GUI.skin.button) { fontSize = Mathf.Clamp(Screen.height / 45, 15, 24), fontStyle = FontStyle.Bold };
    }

    private void DrawStatus()
    {
        var playerHealth = manager.PlayerHealth;
        var playerController = manager.PlayerController;
        GUI.Box(new Rect(18, 18, 300, 132), GUIContent.none);
        GUI.Label(new Rect(30, 22, 270, 34), "PING  /  ОХОТА ЗА ОЧАГОМ", titleStyle);
        var health = playerHealth != null ? playerHealth.CurrentHealth : 0f;
        GUI.Label(new Rect(30, 63, 265, 24), $"Здоровье   {Mathf.CeilToInt(health)} / 100", panelStyle);
        DrawBar(new Rect(30, 90, 240, 13), health / 100f, new Color(0.82f, 0.24f, 0.16f));
        var ammoText = playerController == null ? "—" : playerController.IsReloading ? "Перезарядка…" : $"{playerController.Ammo} / {playerController.ReserveAmmo}";
        GUI.Label(new Rect(30, 108, 265, 24), $"Охотников: {manager.BotsRemaining}    Устранено: {manager.Eliminations}    Дерево: {manager.Wood}", panelStyle);
        GUI.Label(new Rect(Screen.width - 315, 18, 295, 30), $"Боезапас   {ammoText}", panelStyle);

        var zone = manager.Zone;
        if (zone != null)
        {
            var zoneText = zone.SecondsUntilShrink > 0f ? $"Туман сгустится через {Mathf.CeilToInt(zone.SecondsUntilShrink)} с" : $"Круг углей · радиус {zone.CurrentRadius:0} м";
            GUI.Box(new Rect(Screen.width * 0.5f - 145f, 18f, 290f, 34f), zoneText, panelStyle);
        }

        if (playerController != null && playerController.GetComponent<BuildSystem>() is BuildSystem build)
        {
            var buildText = build.IsBuilding ? $"СТРОИТЕЛЬСТВО · {build.SelectedPiece} · Q — выйти" : "Q — стройка · 1/2/3 — элемент";
            GUI.Label(new Rect(22, Screen.height - 58, 440, 32), buildText, panelStyle);
        }
        if (!Application.isMobilePlatform)
            GUI.Label(new Rect(Screen.width - 340, Screen.height - 55, 330, 34), "WASD · Space прыжок · ПКМ камера · ЛКМ огонь · R перезарядка", panelStyle);
        GUI.Label(new Rect(Screen.width * 0.5f - 8f, Screen.height * 0.5f - 15f, 24, 30), "+", titleStyle);
    }

    private static void DrawBar(Rect rect, float fraction, Color color)
    {
        GUI.color = new Color(0f, 0f, 0f, 0.65f);
        GUI.Box(rect, GUIContent.none);
        GUI.color = color;
        GUI.Box(new Rect(rect.x + 2f, rect.y + 2f, Mathf.Max(0f, (rect.width - 4f) * Mathf.Clamp01(fraction)), rect.height - 4f), GUIContent.none);
        GUI.color = Color.white;
    }

    private void DrawTouchButtons()
    {
        const float width = 118f;
        const float height = 58f;
        var right = Screen.width - width - 22f;
        var y = Screen.height - height - 26f;
        if (GUI.Button(new Rect(right, y, width, height), "ОГОНЬ", buttonStyle)) TouchControls.Fire();
        if (GUI.Button(new Rect(right, y - height - 12f, width, height), "ПРЫЖОК", buttonStyle)) TouchControls.Jump();
        if (GUI.Button(new Rect(right - width - 12f, y, width, height), "СТРОЙКА", buttonStyle)) TouchControls.ToggleBuild();
        if (GUI.Button(new Rect(right - width - 12f, y - height - 12f, width, height), "ПОСТАВИТЬ", buttonStyle)) TouchControls.Place();
        if (GUI.Button(new Rect(right - width * 2f - 24f, y - height * 0.5f, width, height), "ЭЛЕМЕНТ", buttonStyle)) TouchControls.CycleBuild();
        GUI.Label(new Rect(24, Screen.height - 165f, 160f, 24f), "Двигай слева", panelStyle);
        GUI.Label(new Rect(Screen.width * 0.48f, Screen.height - 165f, 185f, 24f), "Веди справа — камера", panelStyle);
    }

    private void DrawEndScreen()
    {
        var box = new Rect(Screen.width * 0.5f - 210f, Screen.height * 0.5f - 110f, 420f, 220f);
        GUI.Box(box, GUIContent.none);
        GUI.Label(new Rect(box.x + 20f, box.y + 24f, box.width - 40f, 48f), manager.PlayerWon ? "ОЧАГ УЦЕЛЕЛ" : "ТУМАН ПОГЛОТИЛ ТЕБЯ", titleStyle);
        GUI.Label(new Rect(box.x + 20f, box.y + 80f, box.width - 40f, 30f), $"Устранено охотников: {manager.Eliminations}", panelStyle);
        if (GUI.Button(new Rect(box.x + 105f, box.y + 132f, 210f, 54f), "СНОВА В ЛЕС", buttonStyle)) manager.RestartMatch();
    }
}
