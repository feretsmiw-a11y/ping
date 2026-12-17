using UnityEngine;

[RequireComponent(typeof(Rigidbody))]
public sealed class BotBrain : MonoBehaviour
{
    private Rigidbody body;
    private CombatantHealth health;
    private Transform target;
    private float nextShotAt;
    private float strafeSeed;
    private float verticalSpeed;

    private void Awake()
    {
        body = GetComponent<Rigidbody>();
        health = GetComponent<CombatantHealth>();
        body.constraints = RigidbodyConstraints.FreezeRotation;
        body.interpolation = RigidbodyInterpolation.Interpolate;
        body.collisionDetectionMode = CollisionDetectionMode.Continuous;
        strafeSeed = Random.Range(-1f, 1f);
    }

    private void Start()
    {
        if (ArenaGameManager.Instance != null) target = ArenaGameManager.Instance.Player;
    }

    private void Update()
    {
        if (target == null || health == null || health.IsDead || ArenaGameManager.Instance == null || ArenaGameManager.Instance.IsOver) return;
        var delta = target.position - transform.position;
        delta.y = 0f;
        var distance = delta.magnitude;
        if (distance < 0.01f) return;
        var direction = delta / distance;

        if (distance > 10f)
        {
            var steer = direction + transform.right * strafeSeed * 0.15f;
            if (Physics.SphereCast(transform.position + Vector3.up * 0.8f, 0.35f, steer.normalized, out _, 1.6f, ~0, QueryTriggerInteraction.Ignore))
                steer = Quaternion.Euler(0f, strafeSeed > 0f ? 65f : -65f, 0f) * direction;
            steer.y = 0f;
            steer.Normalize();
            var velocity = body.velocity;
            velocity.x = steer.x * 3.1f;
            velocity.z = steer.z * 3.1f;
            velocity.y = verticalSpeed;
            body.velocity = velocity;
            transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(direction), 5f * Time.deltaTime);
        }
        else
        {
            var velocity = body.velocity;
            velocity.x = 0f;
            velocity.z = 0f;
            velocity.y = verticalSpeed;
            body.velocity = velocity;
            transform.rotation = Quaternion.Slerp(transform.rotation, Quaternion.LookRotation(direction), 7f * Time.deltaTime);
            if (Time.time >= nextShotAt)
            {
                nextShotAt = Time.time + Random.Range(0.85f, 1.45f);
                TryAttack(direction, distance);
            }
        }

        var grounded = Physics.Raycast(transform.position + Vector3.up * 0.1f, Vector3.down, 1.12f, ~0, QueryTriggerInteraction.Ignore);
        if (grounded && verticalSpeed < 0f) verticalSpeed = -1.5f;
        else verticalSpeed -= 22f * Time.deltaTime;
    }

    private void TryAttack(Vector3 direction, float distance)
    {
        if (distance > 24f || Random.value < 0.22f) return;
        var origin = transform.position + Vector3.up * 1.25f + direction * 0.55f;
        var destination = target.position + Vector3.up * 1.1f;
        if (Physics.Linecast(origin, destination, out var hit, ~0, QueryTriggerInteraction.Ignore))
        {
            var victim = hit.collider.GetComponentInParent<CombatantHealth>();
            if (victim != null && victim.IsPlayer) victim.TakeDamage(Random.Range(5f, 9f));
        }
    }
}
