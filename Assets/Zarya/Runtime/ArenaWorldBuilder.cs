using UnityEngine;
using UnityEngine.Rendering;

public static class ArenaWorldBuilder
{
    public static Material GroundMaterial { get; private set; }
    public static Material WoodMaterial { get; private set; }
    public static Material StoneMaterial { get; private set; }
    private static Material forestMaterial;
    private static Material pineLightMaterial;
    private static Material emberMaterial;
    private static Material botWarmMaterial;
    private static Material botCoolMaterial;
    private static Material lootWoodMaterial;
    private static Material lootHealMaterial;
    private static Material lootAmmoMaterial;

    public static void Build()
    {
        Random.InitState(8472);
        PrepareMaterials();
        RenderSettings.ambientLight = new Color(0.38f, 0.42f, 0.47f);
        RenderSettings.fog = true;
        RenderSettings.fogColor = new Color(0.48f, 0.53f, 0.55f);
        RenderSettings.fogDensity = 0.0034f;

        var sunObject = new GameObject("Winter sun");
        sunObject.transform.rotation = Quaternion.Euler(42f, -32f, 0f);
        var sun = sunObject.AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.intensity = 1.1f;
        sun.color = new Color(1f, 0.84f, 0.66f);
        sun.shadows = LightShadows.Soft;

        CreatePrimitive(PrimitiveType.Cube, "The old forest floor", new Vector3(0f, -0.58f, 0f), new Vector3(230f, 1f, 230f), GroundMaterial);
        CreatePrimitive(PrimitiveType.Cylinder, "Hearth clearing", new Vector3(0f, -0.035f, 0f), new Vector3(26f, 0.08f, 26f), MakeMaterial(new Color(0.34f, 0.32f, 0.27f)));
        BuildHearth();
        BuildRuins();
        BuildCabins();
        BuildForest();
        BuildOuterStoneRim();

        var managerObject = new GameObject("Match systems");
        var manager = managerObject.AddComponent<ArenaGameManager>();
        var zone = managerObject.AddComponent<SafeZoneController>();
        manager.Zone = zone;
        zone.Initialize();

        var playerObject = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        playerObject.name = "Wanderer — player";
        playerObject.transform.position = new Vector3(0f, 1.2f, -34f);
        playerObject.GetComponent<Renderer>().sharedMaterial = MakeMaterial(new Color(0.24f, 0.5f, 0.57f));
        var playerBody = playerObject.AddComponent<Rigidbody>();
        playerBody.mass = 70f;
        playerBody.drag = 0f;
        playerBody.angularDrag = 0.05f;
        var playerHealth = playerObject.AddComponent<CombatantHealth>();
        playerHealth.Configure(100f, true, false);
        var buildSystem = playerObject.AddComponent<BuildSystem>();
        var playerController = playerObject.AddComponent<PlayerController>();
        manager.RegisterPlayer(playerObject.transform, playerHealth, playerController);

        var cameraObject = new GameObject("Third person camera");
        cameraObject.tag = "MainCamera";
        var camera = cameraObject.AddComponent<Camera>();
        camera.fieldOfView = 68f;
        camera.nearClipPlane = 0.08f;
        cameraObject.AddComponent<AudioListener>();
        var cameraRig = cameraObject.AddComponent<ThirdPersonCamera>();
        cameraRig.Target = playerObject.transform;
        playerController.Initialize(camera);
        buildSystem.Initialize(camera);

        CreateWeaponVisual(playerObject.transform);
        SpawnBots(manager, playerObject.transform);
        SpawnInitialLoot(manager);
        var hudObject = new GameObject("Match HUD and touch controls");
        hudObject.AddComponent<GameHUD>();
    }

    private static void PrepareMaterials()
    {
        GroundMaterial = MakeMaterial(new Color(0.27f, 0.34f, 0.31f));
        WoodMaterial = MakeMaterial(new Color(0.44f, 0.25f, 0.14f));
        StoneMaterial = MakeMaterial(new Color(0.39f, 0.42f, 0.39f));
        forestMaterial = MakeMaterial(new Color(0.12f, 0.25f, 0.21f));
        pineLightMaterial = MakeMaterial(new Color(0.2f, 0.35f, 0.28f));
        emberMaterial = MakeMaterial(new Color(0.95f, 0.29f, 0.09f));
        botWarmMaterial = MakeMaterial(new Color(0.54f, 0.27f, 0.21f));
        botCoolMaterial = MakeMaterial(new Color(0.39f, 0.32f, 0.48f));
        lootWoodMaterial = MakeMaterial(new Color(0.83f, 0.47f, 0.2f));
        lootHealMaterial = MakeMaterial(new Color(0.35f, 0.95f, 0.65f));
        lootAmmoMaterial = MakeMaterial(new Color(0.96f, 0.75f, 0.22f));
    }

    public static Material LootMaterial(LootPickup.LootType type)
    {
        switch (type)
        {
            case LootPickup.LootType.Heal: return lootHealMaterial;
            case LootPickup.LootType.Ammo: return lootAmmoMaterial;
            default: return lootWoodMaterial;
        }
    }

    public static Material MakeMaterial(Color color, bool transparent = false)
    {
        var shader = Shader.Find("Standard");
        if (shader == null) shader = Shader.Find("Universal Render Pipeline/Lit");
        var material = new Material(shader);
        material.enableInstancing = true;
        material.color = color;
        if (transparent && shader.name == "Standard")
        {
            material.SetFloat("_Mode", 3f);
            material.SetInt("_SrcBlend", (int)BlendMode.SrcAlpha);
            material.SetInt("_DstBlend", (int)BlendMode.OneMinusSrcAlpha);
            material.SetInt("_ZWrite", 0);
            material.DisableKeyword("_ALPHATEST_ON");
            material.EnableKeyword("_ALPHABLEND_ON");
            material.DisableKeyword("_ALPHAPREMULTIPLY_ON");
            material.renderQueue = 3000;
        }
        return material;
    }

    private static GameObject CreatePrimitive(PrimitiveType type, string name, Vector3 position, Vector3 scale, Material material, Transform parent = null)
    {
        var go = GameObject.CreatePrimitive(type);
        go.name = name;
        go.transform.SetParent(parent, true);
        go.transform.position = position;
        go.transform.localScale = scale;
        var renderer = go.GetComponent<Renderer>();
        if (renderer != null) renderer.sharedMaterial = material;
        return go;
    }

    private static void BuildHearth()
    {
        for (var i = 0; i < 10; i++)
        {
            var angle = Mathf.PI * 2f * i / 10f;
            var position = new Vector3(Mathf.Cos(angle) * 5.2f, 0.65f, Mathf.Sin(angle) * 5.2f);
            var stone = CreatePrimitive(PrimitiveType.Cube, "Hearth ring stone", position, new Vector3(1.2f, 1.3f, 0.8f), StoneMaterial);
            stone.transform.rotation = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 4f);
        }
        CreatePrimitive(PrimitiveType.Cylinder, "Ash bowl", new Vector3(0f, 0.28f, 0f), new Vector3(1.7f, 0.45f, 1.7f), StoneMaterial);
        var flame = CreatePrimitive(PrimitiveType.Sphere, "Last ember", new Vector3(0f, 1.1f, 0f), new Vector3(0.7f, 1.2f, 0.7f), emberMaterial);
        flame.GetComponent<Collider>().enabled = false;
        var lightObject = new GameObject("Hearth glow");
        lightObject.transform.position = new Vector3(0f, 2.2f, 0f);
        var light = lightObject.AddComponent<Light>();
        light.type = LightType.Point;
        light.color = new Color(1f, 0.3f, 0.08f);
        light.range = 15f;
        light.intensity = 2.1f;
    }

    private static void BuildRuins()
    {
        for (var i = 0; i < 14; i++)
        {
            var angle = Mathf.PI * 2f * i / 14f;
            var radius = i % 2 == 0 ? 18f : 21f;
            var position = new Vector3(Mathf.Cos(angle) * radius, 1.9f, Mathf.Sin(angle) * radius);
            var pillar = CreatePrimitive(PrimitiveType.Cube, "Oath-circle standing stone", position, new Vector3(1.2f, Random.Range(2.8f, 4.2f), 1.1f), StoneMaterial);
            pillar.transform.rotation = Quaternion.Euler(Random.Range(-4f, 4f), -angle * Mathf.Rad2Deg, Random.Range(-4f, 4f));
            CreatePrimitive(PrimitiveType.Cube, "Stone rune", position + Vector3.up * 0.1f, new Vector3(0.12f, 0.8f, 1.16f), emberMaterial, pillar.transform);
        }
    }

    private static void BuildCabins()
    {
        BuildCabin(new Vector3(31f, 0f, 12f), 0f);
        BuildCabin(new Vector3(-38f, 0f, -10f), 45f);
        BuildCabin(new Vector3(14f, 0f, 42f), -25f);
        BuildCabin(new Vector3(-22f, 0f, 38f), 90f);
    }

    private static void BuildCabin(Vector3 position, float yaw)
    {
        var root = new GameObject("Old timber cabin");
        root.transform.position = position;
        root.transform.rotation = Quaternion.Euler(0f, yaw, 0f);
        CreatePrimitive(PrimitiveType.Cube, "Cabin walls", position + Vector3.up * 1.25f, new Vector3(8f, 2.5f, 6f), WoodMaterial, root.transform);
        var roof = CreatePrimitive(PrimitiveType.Cube, "Cabin roof", position + Vector3.up * 3.1f, new Vector3(9.2f, 0.35f, 7f), StoneMaterial, root.transform);
        roof.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);
        CreatePrimitive(PrimitiveType.Cube, "Door shadow", position + root.transform.forward * 3.05f + Vector3.up * 0.9f, new Vector3(1.2f, 1.8f, 0.1f), MakeMaterial(new Color(0.12f, 0.1f, 0.08f)), root.transform);
        CreatePrimitive(PrimitiveType.Cube, "Window", position + root.transform.right * 2f + Vector3.up * 1.55f + root.transform.forward * 3.08f, new Vector3(1.1f, 0.8f, 0.12f), emberMaterial, root.transform);
    }

    private static void BuildForest()
    {
        for (var i = 0; i < 58; i++)
        {
            var angle = Random.Range(0f, Mathf.PI * 2f);
            var radius = Random.Range(28f, 103f);
            var position = new Vector3(Mathf.Cos(angle) * radius, 0f, Mathf.Sin(angle) * radius);
            if (Vector3.Distance(position, new Vector3(0f, 0f, -34f)) < 12f) continue;
            var height = Random.Range(5f, 9f);
            CreatePrimitive(PrimitiveType.Cylinder, "Pine trunk", position + Vector3.up * (height * 0.24f), new Vector3(0.42f, height * 0.24f, 0.42f), WoodMaterial);
            var lowerCrown = CreatePrimitive(PrimitiveType.Sphere, "Pine crown lower", position + Vector3.up * (height * 0.58f), new Vector3(height * 0.6f, height * 0.54f, height * 0.6f), forestMaterial);
            lowerCrown.GetComponent<Collider>().enabled = false;
            var upperCrown = CreatePrimitive(PrimitiveType.Sphere, "Pine crown upper", position + Vector3.up * (height * 0.85f), new Vector3(height * 0.43f, height * 0.44f, height * 0.43f), pineLightMaterial);
            upperCrown.GetComponent<Collider>().enabled = false;
            if (i % 3 == 0)
            {
                var boulder = CreatePrimitive(PrimitiveType.Sphere, "Moss-covered stone", position + new Vector3(Random.Range(-4f, 4f), 0.65f, Random.Range(-4f, 4f)), Vector3.one * Random.Range(1.2f, 2.6f), StoneMaterial);
                boulder.transform.rotation = Random.rotation;
            }
        }
    }

    private static void BuildOuterStoneRim()
    {
        for (var i = 0; i < 30; i++)
        {
            var angle = Mathf.PI * 2f * i / 30f;
            var radius = 111f + Random.Range(-4f, 4f);
            var position = new Vector3(Mathf.Cos(angle) * radius, Random.Range(1f, 3f), Mathf.Sin(angle) * radius);
            var size = Random.Range(2f, 5f);
            var rock = CreatePrimitive(PrimitiveType.Sphere, "Edge of the old realm", position, new Vector3(size, size * 1.5f, size), StoneMaterial);
            rock.transform.rotation = Random.rotation;
        }
    }

    private static void SpawnBots(ArenaGameManager manager, Transform player)
    {
        for (var i = 0; i < 12; i++)
        {
            var angle = Mathf.PI * 2f * i / 12f + Random.Range(-0.25f, 0.25f);
            var radius = Random.Range(43f, 72f);
            var position = new Vector3(Mathf.Cos(angle) * radius, 1.2f, Mathf.Sin(angle) * radius);
            var bot = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            bot.name = $"Ashbound hunter {i + 1:00}";
            bot.transform.position = position;
            bot.GetComponent<Renderer>().sharedMaterial = i % 2 == 0 ? botWarmMaterial : botCoolMaterial;
            bot.AddComponent<Rigidbody>().mass = 70f;
            bot.AddComponent<CombatantHealth>().Configure(72f, false, true);
            bot.AddComponent<BotBrain>();
            manager.RegisterBot();
        }
    }

    private static void SpawnInitialLoot(ArenaGameManager manager)
    {
        for (var i = 0; i < 24; i++)
        {
            var angle = Random.Range(0f, Mathf.PI * 2f);
            var radius = Random.Range(10f, 82f);
            var position = new Vector3(Mathf.Cos(angle) * radius, 0f, Mathf.Sin(angle) * radius);
            var type = i % 3 == 0 ? LootPickup.LootType.Heal : i % 3 == 1 ? LootPickup.LootType.Ammo : LootPickup.LootType.Wood;
            manager.SpawnLoot(position, type);
        }
    }

    private static void CreateWeaponVisual(Transform player)
    {
        var weapon = CreatePrimitive(PrimitiveType.Cube, "Simple hand-built carbine", player.position + new Vector3(0.48f, 0.72f, 0.42f), new Vector3(0.18f, 0.16f, 0.85f), MakeMaterial(new Color(0.16f, 0.18f, 0.17f)), player);
        weapon.transform.localPosition = new Vector3(0.48f, 0.12f, 0.35f);
        weapon.transform.localRotation = Quaternion.Euler(0f, 0f, 5f);
        weapon.GetComponent<Collider>().enabled = false;
    }
}
