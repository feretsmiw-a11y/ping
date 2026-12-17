using UnityEngine;

public static class TouchControls
{
    public static Vector2 MoveAxis { get; private set; }
    private static Vector2 lookDelta;
    private static bool firePressed;
    private static bool jumpPressed;
    private static bool buildPressed;
    private static bool cycleBuildPressed;
    private static bool placePressed;
    private static int moveFinger = -1;
    private static int lookFinger = -1;
    private static Vector2 moveOrigin;

    public static void Poll()
    {
        MoveAxis = Vector2.zero;
        lookDelta = Vector2.zero;
        if (!Application.isMobilePlatform) return;
        for (var i = 0; i < Input.touchCount; i++)
        {
            var touch = Input.GetTouch(i);
            if (touch.phase == TouchPhase.Began)
            {
                if (touch.position.x < Screen.width * 0.42f && moveFinger < 0)
                {
                    moveFinger = touch.fingerId;
                    moveOrigin = touch.position;
                }
                else if (touch.position.x >= Screen.width * 0.42f && touch.position.y >= Screen.height * 0.42f && lookFinger < 0)
                {
                    lookFinger = touch.fingerId;
                }
            }
            if (touch.fingerId == moveFinger)
            {
                MoveAxis = Vector2.ClampMagnitude((touch.position - moveOrigin) / 90f, 1f);
                if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled) moveFinger = -1;
            }
            else if (touch.fingerId == lookFinger)
            {
                lookDelta += touch.deltaPosition;
                if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled) lookFinger = -1;
            }
        }
    }

    public static Vector2 ConsumeLookDelta() { var value = lookDelta; lookDelta = Vector2.zero; return value; }
    public static bool ConsumeFire() { var value = firePressed; firePressed = false; return value; }
    public static bool ConsumeJump() { var value = jumpPressed; jumpPressed = false; return value; }
    public static bool ConsumeBuild() { var value = buildPressed; buildPressed = false; return value; }
    public static bool ConsumeCycleBuild() { var value = cycleBuildPressed; cycleBuildPressed = false; return value; }
    public static bool ConsumePlace() { var value = placePressed; placePressed = false; return value; }
    public static void Fire() => firePressed = true;
    public static void Jump() => jumpPressed = true;
    public static void ToggleBuild() => buildPressed = true;
    public static void CycleBuild() => cycleBuildPressed = true;
    public static void Place() => placePressed = true;
}
