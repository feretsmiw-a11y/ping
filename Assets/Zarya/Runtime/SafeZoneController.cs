using UnityEngine;

public sealed class SafeZoneController : MonoBehaviour
{
    public float StartRadius = 92f;
    public float EndRadius = 20f;
    public float Delay = 35f;
    public float ShrinkDuration = 210f;
    public float CurrentRadius { get; private set; }
    public float SecondsUntilShrink { get; private set; }

    private LineRenderer ring;
    private CombatantHealth[] combatants = System.Array.Empty<CombatantHealth>();
    private float nextDrawAt;
    private float nextScanAt;
    private const int Segments = 128;

    public void Initialize()
    {
        CurrentRadius = StartRadius;
        var lineObject = new GameObject("Ember Circle — boundary");
        lineObject.transform.SetParent(transform, false);
        ring = lineObject.AddComponent<LineRenderer>();
        ring.useWorldSpace = true;
        ring.loop = true;
        ring.positionCount = Segments;
        ring.startWidth = 0.42f;
        ring.endWidth = 0.42f;
        ring.sharedMaterial = ArenaWorldBuilder.MakeMaterial(new Color(0.95f, 0.34f, 0.12f));
        ring.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        ring.receiveShadows = false;
        DrawRing();
    }

    private void Update()
    {
        var elapsed = Time.time - (ArenaGameManager.Instance != null ? ArenaGameManager.Instance.MatchStartedAt : Time.time);
        SecondsUntilShrink = Mathf.Max(0f, Delay - elapsed);
        var progress = Mathf.Clamp01((elapsed - Delay) / Mathf.Max(1f, ShrinkDuration));
        CurrentRadius = Mathf.Lerp(StartRadius, EndRadius, progress);
        if (Time.time >= nextDrawAt)
        {
            nextDrawAt = Time.time + 0.2f;
            DrawRing();
        }
        var manager = ArenaGameManager.Instance;
        if (manager == null || manager.IsOver) return;
        DamageOutside(manager.PlayerHealth, manager.Player);
        if (Time.time >= nextScanAt)
        {
            nextScanAt = Time.time + 0.75f;
            combatants = FindObjectsByType<CombatantHealth>(FindObjectsSortMode.None);
        }
        foreach (var bot in combatants)
        {
            if (bot != null && !bot.IsPlayer && !bot.IsDead) DamageOutside(bot, bot.transform);
        }
    }

    private void DamageOutside(CombatantHealth health, Transform subject)
    {
        if (health == null || subject == null) return;
        var offset = subject.position - transform.position;
        offset.y = 0f;
        if (offset.magnitude > CurrentRadius) health.TakeDamage(8f * Time.deltaTime);
    }

    private void DrawRing()
    {
        if (ring == null) return;
        for (var i = 0; i < Segments; i++)
        {
            var angle = Mathf.PI * 2f * i / Segments;
            ring.SetPosition(i, transform.position + new Vector3(Mathf.Cos(angle) * CurrentRadius, 0.06f, Mathf.Sin(angle) * CurrentRadius));
        }
    }
}
