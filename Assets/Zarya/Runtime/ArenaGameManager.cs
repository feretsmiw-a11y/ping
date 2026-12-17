using UnityEngine;
using UnityEngine.SceneManagement;

public sealed class ArenaGameManager : MonoBehaviour
{
    public static ArenaGameManager Instance { get; private set; }

    public Transform Player { get; private set; }
    public CombatantHealth PlayerHealth { get; private set; }
    public PlayerController PlayerController { get; private set; }
    public SafeZoneController Zone { get; set; }
    public int Wood { get; private set; } = 30;
    public int BotsRemaining { get; private set; }
    public int Eliminations { get; private set; }
    public bool IsOver { get; private set; }
    public bool PlayerWon { get; private set; }
    public float MatchStartedAt { get; private set; }

    private void Awake()
    {
        Instance = this;
        MatchStartedAt = Time.time;
        Time.timeScale = 1f;
    }

    public void RegisterPlayer(Transform player, CombatantHealth health, PlayerController controller)
    {
        Player = player;
        PlayerHealth = health;
        PlayerController = controller;
    }

    public void RegisterBot() => BotsRemaining++;

    public void BotEliminated(Vector3 position)
    {
        BotsRemaining = Mathf.Max(0, BotsRemaining - 1);
        Eliminations++;
        SpawnLoot(position, LootPickup.LootType.Wood);
        if (BotsRemaining == 0 && !IsOver) EndMatch(true);
    }

    public void AddWood(int amount) => Wood = Mathf.Max(0, Wood + amount);

    public bool SpendWood(int amount)
    {
        if (Wood < amount) return false;
        Wood -= amount;
        return true;
    }

    public void EndMatch(bool won)
    {
        if (IsOver) return;
        IsOver = true;
        PlayerWon = won;
    }

    public void SpawnLoot(Vector3 position, LootPickup.LootType type)
    {
        var pickup = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        pickup.name = $"Loot - {type}";
        pickup.transform.position = position + Vector3.up * 0.8f;
        pickup.transform.localScale = Vector3.one * 0.55f;
        var pickupCollider = pickup.GetComponent<Collider>();
        if (pickupCollider != null) pickupCollider.enabled = false;
        var renderer = pickup.GetComponent<Renderer>();
        renderer.sharedMaterial = ArenaWorldBuilder.LootMaterial(type);
        pickup.AddComponent<LootPickup>().Type = type;
    }

    public void RestartMatch()
    {
        Time.timeScale = 1f;
        SceneManager.LoadScene(SceneManager.GetActiveScene().buildIndex);
    }
}
