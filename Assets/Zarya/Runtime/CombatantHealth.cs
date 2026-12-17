using UnityEngine;

public sealed class CombatantHealth : MonoBehaviour
{
    [SerializeField] private float maxHealth = 100f;
    [SerializeField] private bool isPlayer;
    private bool countsAsBot = true;
    public float CurrentHealth { get; private set; }
    public float MaxHealth => maxHealth;
    public bool IsPlayer => isPlayer;
    public bool IsDead { get; private set; }

    private void Awake() => CurrentHealth = maxHealth;

    public void Configure(float health, bool player, bool countForMatch = true)
    {
        maxHealth = health;
        isPlayer = player;
        countsAsBot = countForMatch;
        CurrentHealth = health;
    }

    public void TakeDamage(float amount)
    {
        if (IsDead || amount <= 0f) return;
        CurrentHealth = Mathf.Max(0f, CurrentHealth - amount);
        if (CurrentHealth <= 0f) Die();
    }

    public void Heal(float amount)
    {
        if (!IsDead) CurrentHealth = Mathf.Min(maxHealth, CurrentHealth + Mathf.Max(0f, amount));
    }

    private void Die()
    {
        if (IsDead) return;
        IsDead = true;
        var manager = ArenaGameManager.Instance;
        if (isPlayer)
        {
            if (manager != null) manager.EndMatch(false);
        }
        else
        {
            if (countsAsBot && manager != null) manager.BotEliminated(transform.position);
            Destroy(gameObject, 0.2f);
        }
    }
}
