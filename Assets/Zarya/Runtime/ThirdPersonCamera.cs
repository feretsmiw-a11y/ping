using UnityEngine;

public sealed class ThirdPersonCamera : MonoBehaviour
{
    public Transform Target { get; set; }
    public float Yaw { get; private set; }
    private float pitch = 20f;
    private const float Distance = 6.2f;

    private void LateUpdate()
    {
        if (Target == null) return;
        if (Application.isMobilePlatform)
        {
            var look = TouchControls.ConsumeLookDelta();
            Yaw += look.x * 0.12f;
            pitch = Mathf.Clamp(pitch - look.y * 0.1f, 5f, 55f);
        }
        else if (Input.GetMouseButton(1))
        {
            Yaw += Input.GetAxis("Mouse X") * 3.2f;
            pitch = Mathf.Clamp(pitch - Input.GetAxis("Mouse Y") * 2.4f, 5f, 55f);
        }

        var rotation = Quaternion.Euler(pitch, Yaw, 0f);
        var focus = Target.position + Vector3.up * 1.35f;
        var desired = focus - rotation * Vector3.forward * Distance;
        if (Physics.Linecast(focus, desired, out var hit, ~0, QueryTriggerInteraction.Ignore))
            desired = hit.point + hit.normal * 0.18f;
        transform.SetPositionAndRotation(desired, rotation);
    }
}
