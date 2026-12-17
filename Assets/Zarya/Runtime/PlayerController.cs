using UnityEngine;

[RequireComponent(typeof(Rigidbody))]
public sealed class PlayerController : MonoBehaviour
{
    public Camera ViewCamera { get; set; }
    public float MoveSpeed = 7.2f;
    public int Ammo { get; private set; } = 30;
    public int ReserveAmmo { get; private set; } = 120;
    public bool IsReloading { get; private set; }

    private Rigidbody body;
    private CombatantHealth health;
    private BuildSystem buildSystem;
    private ThirdPersonCamera cameraRig;
    private float nextShotAt;
    private float reloadEndsAt;
    private float verticalSpeed;
    private const int MagazineSize = 30;

    private void Awake()
    {
        body = GetComponent<Rigidbody>();
        health = GetComponent<CombatantHealth>();
        buildSystem = GetComponent<BuildSystem>();
        body.constraints = RigidbodyConstraints.FreezeRotation;
        body.interpolation = RigidbodyInterpolation.Interpolate;
        body.collisionDetectionMode = CollisionDetectionMode.Continuous;
    }

    public void Initialize(Camera camera)
    {
        ViewCamera = camera;
        cameraRig = camera != null ? camera.GetComponent<ThirdPersonCamera>() : null;
    }

    private void Update()
    {
        var manager = ArenaGameManager.Instance;
        if (manager == null || manager.IsOver || health == null || health.IsDead) return;

        var input = Application.isMobilePlatform
            ? TouchControls.MoveAxis
            : new Vector2(Input.GetAxisRaw("Horizontal"), Input.GetAxisRaw("Vertical"));
        input = Vector2.ClampMagnitude(input, 1f);
        var yaw = cameraRig != null ? cameraRig.Yaw : transform.eulerAngles.y;
        var forward = Quaternion.Euler(0f, yaw, 0f) * Vector3.forward;
        var right = Quaternion.Euler(0f, yaw, 0f) * Vector3.right;
        var move = right * input.x + forward * input.y;
        if (move.sqrMagnitude > 1f) move.Normalize();

        var grounded = Physics.Raycast(transform.position + Vector3.up * 0.1f, Vector3.down, 1.2f, ~0, QueryTriggerInteraction.Ignore);
        if (grounded && verticalSpeed < 0f) verticalSpeed = -1.8f;
        else verticalSpeed -= 22f * Time.deltaTime;
        var jump = Application.isMobilePlatform ? TouchControls.ConsumeJump() : Input.GetKeyDown(KeyCode.Space);
        if (grounded && jump) verticalSpeed = 8.2f;

        var velocity = body.velocity;
        velocity.x = move.x * MoveSpeed;
        velocity.z = move.z * MoveSpeed;
        velocity.y = verticalSpeed;
        body.velocity = velocity;

        if (move.sqrMagnitude > 0.05f)
        {
            var targetRotation = Quaternion.LookRotation(move, Vector3.up);
            transform.rotation = Quaternion.Slerp(transform.rotation, targetRotation, 12f * Time.deltaTime);
        }

        if (Input.GetKeyDown(KeyCode.R)) BeginReload();
        if (IsReloading && Time.time >= reloadEndsAt) FinishReload();
        if (Application.isMobilePlatform ? TouchControls.ConsumeFire() : Input.GetMouseButton(0))
        {
            if (buildSystem == null || !buildSystem.IsBuilding) Fire();
        }
    }

    private void Fire()
    {
        if (Time.time < nextShotAt || IsReloading) return;
        if (Ammo <= 0) { BeginReload(); return; }
        nextShotAt = Time.time + 0.105f;
        Ammo--;
        if (ViewCamera == null) return;
        var ray = new Ray(ViewCamera.transform.position, ViewCamera.transform.forward);
        if (Physics.Raycast(ray, out var hit, 110f, ~0, QueryTriggerInteraction.Ignore))
        {
            var target = hit.collider.GetComponentInParent<CombatantHealth>();
            if (target != null && !target.IsPlayer) target.TakeDamage(34f);
        }
    }

    private void BeginReload()
    {
        if (IsReloading || Ammo >= MagazineSize || ReserveAmmo <= 0) return;
        IsReloading = true;
        reloadEndsAt = Time.time + 1.35f;
    }

    private void FinishReload()
    {
        var needed = MagazineSize - Ammo;
        var loaded = Mathf.Min(needed, ReserveAmmo);
        Ammo += loaded;
        ReserveAmmo -= loaded;
        IsReloading = false;
    }

    public void AddAmmo(int amount) => ReserveAmmo = Mathf.Min(240, ReserveAmmo + Mathf.Max(0, amount));
}
