using UnityEngine;

public sealed class ArenaEntry : MonoBehaviour
{
    private void Start()
    {
        ArenaWorldBuilder.Build();
    }
}
