// TODO: This was written WAYYY before HUDElement or before we had any UI framework. Rewrite it before 1.0 you dope.
//  my paws are big and soft :3 paypal me 20 bucks

class Weaponbar ui {
  mixin UIDrawer;

  enum BarState {
    BAR_HIDDEN = 0,
    BAR_APPEARING,
    BAR_SHOWING,
    BAR_DISAPPEARING
  }

  // Drawing
  Font fnt;
  PlayerInfo player;
  double alpha;
  BarState bstate;
  double stateTime;
  bool show, isWaiting;
  bool isSuppressed;           // Is currently being hidden because of a new weapon cooldown

  // Selected weapon
  bool curWeaponFound;
  int wSlot, wIndex;
  int cooldown;

  // Weapon selection animation
  double wChangeTime;
  int wOutSlot, wOutIndex;

  TextureID selTex, wepEmpty;

  String slotKeybinds[10];

  Vector2 startPos;
  Vector2 fntSize;
  float spacing;              // Space between weapons
  float vertSpacing;
  int iconSize;               // Size of each icon slot (squared)
  int selIconSize;            // Size of selection icon
  float numScale;             // number font scale
  float numLowerScale;        // number (lower) font scale
  float numVertSpacing;       // Number vertical padding above icon
  float numLowerVertSpacing;  // Number vertical padding below icon

  int drawSlotCount;
  int drawSlots[10];
  int drawSlotSizes[10];

  const selInTime = 0.11;     // Time to animate selection frame in
  const selOutTime = 0.11;    // Ditto Out
  const appearTime = 0.06;    // Fade in time for whole bar (roughly 2 ticks)
  const disappearTime = 0.2;  // Time to fade out after being on screen too long

  const ITICKRATE = double(1.0 / 35.0);

  void updateDrawVars() {
    if (bstate == BAR_HIDDEN) return;
    
    float s = patWpnBar_scale;
    iconSize = 64 * s;
    selIconSize = 72 * s;

    float fs = s * patWpnBar_fontScale;
    numScale = 1.1 * fs;
    numLowerScale = 0.85 * fs;
    numVertSpacing = 7 * fs;
    numLowerVertSpacing = 10 * fs;

    spacing = patWpnBar_spacing * s;
    if (patWpnBar_showAmmo)
      vertSpacing = (88 * s) + numVertSpacing + numLowerVertSpacing;
    else
      vertSpacing = (68 + patWpnBar_spacing) * s;

    fntSize = (fnt.GetCharWidth("0"), fnt.GetHeight()) * numScale;

    // Find occupied weapon slots
    drawSlotCount = 0;
    for (int x = 0; x < 10; x++) {
      int slot = patWpnBar_slot0Last ? (x + 1) % 10 : x;

      int slotSize = player.weapons.SlotSize(slot);
      for (int y = 0; y < slotSize; y++) {
        if (player.mo.FindInventory(player.weapons.GetWeapon(slot, y))) {
          drawSlotSizes[drawSlotCount] = slotSize;
          drawSlots[drawSlotCount++] = slot;
          break;
        }
      }
    }
    
    int xOff = patWpnBar_xOffset * 8;
    switch (patWpnBar_location) {
      case 2:   // left
        startPos.X = 5 + xOff;
        break;
      case 3:   // right
        startPos.X = virtualScreenSize.X - (drawSlotCount * (iconSize + spacing)) - 5 - xOff;
        break;
      default:  // center
        startPos.X = (virtualScreenSize.x / 2.0) - ((drawSlotCount * (iconSize + spacing)) / 2.0) + xOff;
        break;
    }

    int yOff = patWpnBar_yOffset * 8;
    switch (patWpnBar_location) {
      case 0:   // bottom
        startPos.Y = virtualScreenSize.Y - 305 - yOff;
        break;
      default:  // top
        startPos.Y = (patWpnBar_showKey ? (fntSize.Y + numVertSpacing) : 0) + 5 + yOff;
        break;
    }
  }

  void Init() {
    fnt = "SEL21OFONT";
    alpha = 1;
    curWeaponFound = false;
    bstate = BAR_HIDDEN;

    selTex = TexMan.CheckForTexture("ZSEL", TexMan.Type_Any);
    wepEmpty = TexMan.CheckForTexture("WPNEMPTY", TexMan.Type_Any);
    TexMan.MakeReady(selTex);
    TexMan.MakeReady(wepEmpty);

    getSlotKeybinds();

    wSlot = -1;
  }

  void getSlotKeybinds() {
    for(int i = 0; i < 10; i++) {
      slotKeybinds[i] = UIHelper.FilterKeybinds(String.Format("$<slot %d>$", i), shortMode: true);
      if (slotKeybinds[i].length() > 5) {
        slotKeybinds[i] = UIHelper.RemoveVowels(slotKeybinds[i]).mid(0, 5);
      }
    }
  }

  void SetVirtualScreenSize(Vector2 newVirtualSize) {
    screenSize = (Screen.GetWidth(), Screen.GetHeight());
    virtualScreenSize = newVirtualSize;
    calcTightScreen();
    calcUltrawide();
  }

  void Tick(uint ticks) {
    if (!player) {
      bstate = BAR_HIDDEN;
      return;
    }

    double time = double(ticks) * ITICKRATE;
    int deltaSlot = wSlot;
    int deltaIndex = wIndex;
    bool oldWeapon = curWeaponFound;

    if (cooldown) cooldown--;

    if (player.PendingWeapon && player.PendingWeapon != WP_NOCHANGE)
      [curWeaponFound, wSlot, wIndex] = player.weapons.LocateWeapon(player.PendingWeapon.GetClass());
    else if (player.ReadyWeapon)
      [curWeaponFound, wSlot, wIndex] = player.weapons.LocateWeapon(player.ReadyWeapon.GetClass());
    else
      curWeaponFound = false;

    // If there have been changes to the currently selected weapon, signal animation start
    // Don't trigger on the first weapon; you spawn with that.
    if (deltaSlot >= 0 && curWeaponFound && (deltaSlot != wSlot || deltaIndex != wIndex)) {
      wOutSlot = deltaSlot;
      wOutIndex = deltaIndex;
      wChangeTime = time;
      getSlotKeybinds();

      // If we are cooling down, don't respond to this event
      if (!cooldown) {
        // If we aren't showing wait 1 frame to check for the timeout
        isWaiting = bstate != BAR_SHOWING;
        if (!isWaiting) stateTime = time;   // Refresh timeout when we are already showing
      }
    }
    else if (bstate == BAR_APPEARING && time - stateTime >= appearTime) {
      bstate = BAR_SHOWING;
      stateTime = time;
    }
    else if (bstate == BAR_DISAPPEARING && time - stateTime >= disappearTime) {
      bstate = BAR_HIDDEN;
      stateTime = time;
    }
    else if (bstate == BAR_SHOWING && time - stateTime >= patWpnBar_duration) {
      bstate = BAR_DISAPPEARING;
      stateTime = time;
    }
    else if (isWaiting) {
      if (InvCount("newweaponcooldown") || cooldown) {
        bstate = BAR_HIDDEN;
        isSuppressed = true;
      } else {
        bstate = bstate == BAR_HIDDEN ? BAR_APPEARING : BAR_SHOWING;
      }
      stateTime = time;
      isWaiting = false;
    }
    else if (bstate == BAR_SHOWING && InvCount("newweaponcooldown")) {
      // Hide the bar if a new weapon cooldown is started
      bstate = BAR_DISAPPEARING;
      stateTime = time;
      isSuppressed = true;
    }
    else if (isSuppressed) {
      // If we are suppressed due to a cooldown, when the cooldown ends show the bar
      if (!InvCount("newweaponcooldown") && !cooldown) {
        isSuppressed = false;

        if (bstate == BAR_HIDDEN) {
          bstate = BAR_APPEARING;
          stateTime = time;
          isWaiting = false;
        }
      }
    }

    updateDrawVars();
  }

  protected int InvCount(class<Inventory> inv, int defValue = 0) {
    let i = player ? player.mo.FindInventory(inv) : null;
    return i ? (i.Amount < 0 ? 1 : i.Amount) : defValue;
  }

  void Draw(uint ticks, double tm, double a = 1.0, Vector2 offset = (0, 0)) {
    if (bstate == BAR_HIDDEN) return;

    Dawn d = Dawn(player.mo);
    Vector2 vSize = virtualScreenSize;

    double time = (double(ticks) * ITICKRATE) + (tm * ITICKRATE);
    double stateTM = bstate == BAR_APPEARING ?  clamp((time - stateTime) / appearTime, 0.0, 1.0) : clamp((time - stateTime) / disappearTime, 0.0, 1.0);    // State TM is only used for these two states

    if (bstate != BAR_SHOWING)
      a *= bstate == BAR_APPEARING ? stateTM : 1.0 - stateTM;
    a *= alpha;

    bool drawSelect;
    Vector2 selectPos;

    // Draw occupied weapon slots
    for (int x = 0; x < drawSlotCount; x++) {
      Vector2 colPos = startPos + (x * (iconSize + spacing), 0);
      if (patWpnBar_shake) colPos += offset;

      // Draw Slot #
      if (patWpnBar_showKey) {
        double offx = -(fntSize.X * slotKeybinds[drawSlots[x]].length()) / 2;
        Screen.DrawText(fnt, Font.CR_WHITE,
          (colPos.x + (iconSize / 2.0) + offx) / numScale,
          (colPos.y - fntSize.Y - numVertSpacing) / numScale, 
          slotKeybinds[drawSlots[x]],
          DTA_VirtualWidthF, vSize.x / numScale,
          DTA_VirtualHeightF, vSize.y / numScale,
          DTA_KeepRatio, true,
          DTA_Alpha, a * alpha,
          DTA_Monospace,
          MONO_CellCenter,
          DTA_Spacing, int(fntSize.X / numScale),
          DTA_Filtering, true
        );
      }

      int y1 = patWpnBar_reverse ? drawSlotSizes[x] - 1 : 0;
      int y2 = patWpnBar_reverse ? -1 : drawSlotSizes[x];
      int yStep = patWpnBar_reverse ? -1 : 1;
      int yCount = 0;

      for (int y = y1; y != y2; y += yStep) {
        Vector2 pos = colPos + (0, vertSpacing * yCount);
        
        // Draw weapon icon or placeholder
        let type = player.weapons.GetWeapon(drawSlots[x], y);
        WeaponBase wep = WeaponBase(player.mo.FindInventory(type));
        SelacoWeapon sWeapon = SelacoWeapon(wep);
        if (!wep) continue;
        yCount++;

        if (curWeaponFound && wSlot == drawSlots[x] && wIndex == y) {
          drawSelect = true;
          selectPos = pos;
        }

        int a1 = InvCount(wep.AmmoType2, -1);
        int a2 = InvCount(wep.AmmoType1, -1);
        bool usesAmmo = a1 + a2 >= -1;
        bool noAmmo = usesAmmo && !(max(0, a1) + max(0, a2) > 0);
        double thisAlpha = a * (noAmmo ? 0.5 : 1.0);

        TextureID icon = wep.icon.isValid() ? wep.icon : wepEmpty;
        screen.DrawTexture(icon, true, pos.x, pos.y,
          DTA_KeepRatio, true,
          DTA_DestWidth, iconSize, DTA_DestHeight, iconSize,
          DTA_VirtualWidthF, vSize.x, DTA_VirtualHeightF, vSize.y, 
          DTA_Alpha, thisAlpha,
          DTA_Filtering, true,
          DTA_Desaturate, noAmmo ? 255 : 0
        );

        // Draw ammo count
        if (usesAmmo && patWpnBar_showAmmo) {
          string ammoCount;

          if (d && (d.hasBottomLessMags || (sWeapon && sWeapon.hasUpgradeClass("BottomlessTrait")))) {
            a1 = max(0, a1) + max(0, a2);
            ammoCount = String.Format("%d", a1);
          } else {
            ammoCount = String.Format("%s%s%s", 
              a1 >= 0 ? ""..a1 : "",
              a1 >= 0 && a2 >= 0 ? "/" : "",
              a2 >= 0 ? ""..a2 : ""
            );
          }
          int ammoCountWidth = fnt.StringWidth(ammoCount) * numLowerScale;
          Screen.DrawText(fnt, Font.CR_WHITE,
            (pos.x + (iconSize / 2.0) - (ammoCountWidth / 2.0)) / numLowerScale,
            (pos.y + iconSize + numLowerVertSpacing) / numLowerScale, 
            ammoCount,
            DTA_VirtualWidthF, vSize.x / numLowerScale,
            DTA_VirtualHeightF, vSize.y / numLowerScale,
            DTA_KeepRatio, true,
            DTA_Alpha, thisAlpha,
            DTA_Filtering, true
          );
        }
      }
    }
    
    // Draw selection frame
    if (drawSelect) {
      // Animate? 
      double te = time - wChangeTime;
      double etm = te / selInTime;
      // center on icon
      selectPos.X += iconSize / 2.0;

      if (te < selInTime) {
        Vector2 isize = (selIconSize, selIconSize) * UIMath.Lerpf(1.25, 1.0, etm);
        float offsetY = UIMath.Lerpf(selIconSize / 4.0, 0.0, etm);
        screen.DrawTexture(selTex, true,
          selectPos.X - (isize.x / 2.0),
          selectPos.Y - ((isize.y - selIconSize) / 2.0) + offsetY - 2,
          DTA_KeepRatio, true,
          DTA_DestWidthF, isize.x, DTA_DestHeightF, isize.y,
          DTA_VirtualWidthF, vSize.x, DTA_VirtualHeightF, vSize.y,
          DTA_Alpha, a * etm,
          DTA_Filtering, true
        );
      } else {
        screen.DrawTexture(selTex, true, selectPos.X - (selIconSize / 2.0), selectPos.Y - 2,
          DTA_KeepRatio, true,
          DTA_DestWidth, selIconSize, DTA_DestHeight, selIconSize,
          DTA_VirtualWidthF, vSize.x, DTA_VirtualHeightF, vSize.y,
          DTA_Alpha, a,
          DTA_Filtering, true
        );
      }
    }
  }
}