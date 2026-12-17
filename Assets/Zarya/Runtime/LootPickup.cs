using UnityEngine;

public sealed class LootPickup : MonoBehaviour
{
    public enum LootType { Wood, Heal, Ammo }
    public LootType Type;
    private Vector3 basePosition;
    private float phase;

    private void Start()
    {
        basePosition = transform.position;
        phase = Random.Range(0f, 6.28f);
    }

    private void Update()
    {
        transform.position = basePosition + Vector3.up * (0.18f + Mathf.Sin(Time.time * 2.2f + phase) * 0.15f);
        transform.Rotate(0f, 75f * Time.deltaTime, 0f, Space.World);
        var player = ArenaGameManager.Instance != null ? ArenaGameManager.Instance.Player : null;
        if (player == null || Vector3.SqrMagnitude(player.position - transform.position) > 2.6f * 2.6f) return;
        var manager = ArenaGameManager.Instance;
        switch (Type)
        {
            case LootType.Wood: manager.AddWood(12); break;
            case LootType.Heal: manager.PlayerHealth?.Heal(22f); break;
            case LootType.Ammo: manager.PlayerController?.AddAmmo(36); break;
        }
        Destroy(gameObject);
    }
}
