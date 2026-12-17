using UnityEngine;

public sealed class BuildSystem : MonoBehaviour
{
    public enum PieceType { Wall, Floor, Pillar }
    public bool IsBuilding { get; private set; }
    public PieceType SelectedPiece { get; private set; } = PieceType.Wall;

    private Camera viewCamera;
    private GameObject preview;
    private Renderer previewRenderer;
    private Material validMaterial;
    private Material invalidMaterial;
    private Vector3 targetPosition;
    private bool hasTarget;
    private const float Grid = 2f;

    public void Initialize(Camera camera)
    {
        viewCamera = camera;
        validMaterial = ArenaWorldBuilder.MakeMaterial(new Color(0.35f, 0.9f, 0.42f, 0.55f), true);
        invalidMaterial = ArenaWorldBuilder.MakeMaterial(new Color(0.95f, 0.25f, 0.18f, 0.55f), true);
        preview = GameObject.CreatePrimitive(PrimitiveType.Cube);
        preview.name = "Build preview";
        previewRenderer = preview.GetComponent<Renderer>();
        previewRenderer.sharedMaterial = validMaterial;
        var collider = preview.GetComponent<Collider>();
        if (collider != null) collider.enabled = false;
        preview.SetActive(false);
    }

    private void Update()
    {
        if (ArenaGameManager.Instance == null || ArenaGameManager.Instance.IsOver) return;
        if (Application.isMobilePlatform)
        {
            if (TouchControls.ConsumeBuild()) IsBuilding = !IsBuilding;
            if (TouchControls.ConsumeCycleBuild()) CyclePiece();
        }
        else
        {
            if (Input.GetKeyDown(KeyCode.Q)) IsBuilding = !IsBuilding;
            if (Input.GetKeyDown(KeyCode.Alpha1)) SelectPiece(PieceType.Wall);
            if (Input.GetKeyDown(KeyCode.Alpha2)) SelectPiece(PieceType.Floor);
            if (Input.GetKeyDown(KeyCode.Alpha3)) SelectPiece(PieceType.Pillar);
        }

        if (!IsBuilding)
        {
            if (Application.isMobilePlatform) TouchControls.ConsumePlace();
            if (preview != null) preview.SetActive(false);
            return;
        }
        UpdatePreview();
        var place = Application.isMobilePlatform ? TouchControls.ConsumePlace() : Input.GetMouseButtonDown(0);
        if (place && hasTarget) PlacePiece();
    }

    public void SelectPiece(PieceType type) => SelectedPiece = type;

    private void CyclePiece()
    {
        SelectedPiece = (PieceType)(((int)SelectedPiece + 1) % 3);
    }

    private void UpdatePreview()
    {
        if (viewCamera == null || preview == null) return;
        var size = PieceSize(SelectedPiece);
        preview.transform.localScale = size;
        var ray = viewCamera.ScreenPointToRay(new Vector3(Screen.width * 0.5f, Screen.height * 0.5f, 0f));
        hasTarget = Physics.Raycast(ray, out var hit, 28f, ~0, QueryTriggerInteraction.Ignore);
        if (!hasTarget)
        {
            preview.SetActive(false);
            return;
        }
        var snappedX = Mathf.Round(hit.point.x / Grid) * Grid;
        var snappedZ = Mathf.Round(hit.point.z / Grid) * Grid;
        targetPosition = new Vector3(snappedX, hit.point.y + size.y * 0.5f, snappedZ);
        var distance = Vector3.Distance(transform.position, targetPosition);
        var valid = distance <= 14f && ArenaGameManager.Instance.Wood >= PieceCost(SelectedPiece);
        preview.SetActive(true);
        preview.transform.SetPositionAndRotation(targetPosition, Quaternion.identity);
        previewRenderer.sharedMaterial = valid ? validMaterial : invalidMaterial;
        hasTarget = valid;
    }

    private void PlacePiece()
    {
        var cost = PieceCost(SelectedPiece);
        if (!ArenaGameManager.Instance.SpendWood(cost)) return;
        var piece = GameObject.CreatePrimitive(PrimitiveType.Cube);
        piece.name = $"Built {SelectedPiece}";
        piece.transform.SetPositionAndRotation(targetPosition, Quaternion.identity);
        piece.transform.localScale = PieceSize(SelectedPiece);
        piece.GetComponent<Renderer>().sharedMaterial = ArenaWorldBuilder.WoodMaterial;
        var health = piece.AddComponent<CombatantHealth>();
        health.Configure(160f, false, false);
        if (preview != null) preview.SetActive(false);
    }

    private static int PieceCost(PieceType type)
    {
        switch (type)
        {
            case PieceType.Floor: return 12;
            case PieceType.Pillar: return 6;
            default: return 10;
        }
    }

    private static Vector3 PieceSize(PieceType type)
    {
        switch (type)
        {
            case PieceType.Floor: return new Vector3(3f, 0.22f, 3f);
            case PieceType.Pillar: return new Vector3(0.62f, 3f, 0.62f);
            default: return new Vector3(3f, 3f, 0.3f);
        }
    }
}
