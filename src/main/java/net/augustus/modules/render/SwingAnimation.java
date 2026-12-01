package net.augustus.modules.render;

import java.awt.Color;
import net.augustus.modules.Categorys;
import net.augustus.modules.Module;
import net.augustus.settings.DoubleValue;
import net.augustus.settings.StringValue;

public class SwingAnimation extends Module {
   public final StringValue animationMode;
   public final DoubleValue scale;
   public final DoubleValue speed;
   public final DoubleValue posX;
   public final DoubleValue posY;
   public final DoubleValue posZ;
   public final DoubleValue yaw;
   public final DoubleValue roll;
   public final DoubleValue yawOffset;
   public final DoubleValue pitch;
   public final DoubleValue swingAmplitude;
   public final DoubleValue swingForward;
   public final DoubleValue swingDistance;
   public final DoubleValue swingRotateX1;
   public final DoubleValue swingRotateX2;
   public final DoubleValue equipOffset;

   public SwingAnimation() {
       super("SwingAnimation", "SchlagAnimation", new Color(235, 64, 52), Categorys.RENDER);
      this.animationMode = new StringValue(this, "AnimationMode", "Shift", new String[]{"None", "Shift"});
      this.scale = this.shiftSetting(new DoubleValue(this, "Scale", 1.0, 0.4, 2.0, 2));
      this.speed = this.shiftSetting(new DoubleValue(this, "Speed", 1.0, 0.25, 3.0, 2));
      this.posX = this.shiftSetting(new DoubleValue(this, "PosX", 0.56, -2.0, 2.0, 3));
      this.posY = this.shiftSetting(new DoubleValue(this, "PosY", -0.32, -2.0, 2.0, 3));
      this.posZ = this.shiftSetting(new DoubleValue(this, "PosZ", -0.72, -2.0, 2.0, 3));
      this.yaw = this.shiftSetting(new DoubleValue(this, "Yaw", 80.0, -180.0, 180.0, 1));
      this.roll = this.shiftSetting(new DoubleValue(this, "Roll", 45.0, -180.0, 180.0, 1));
      this.yawOffset = this.shiftSetting(new DoubleValue(this, "Yaw2", -10.0, -180.0, 180.0, 1));
      this.pitch = this.shiftSetting(new DoubleValue(this, "Pitch", -70.0, -180.0, 180.0, 1));
      this.swingAmplitude = this.shiftSetting(new DoubleValue(this, "Swing", 1.0, 0.0, 2.0, 2));
      this.swingForward = this.shiftSetting(new DoubleValue(this, "Forward", 0.3, 0.0, 1.5, 2));
      this.swingDistance = this.shiftSetting(new DoubleValue(this, "Distance", 0.4, 0.0, 2.0, 2));
      this.swingRotateX1 = this.shiftSetting(new DoubleValue(this, "RotateX1", -100.0, -360.0, 360.0, 0));
      this.swingRotateX2 = this.shiftSetting(new DoubleValue(this, "RotateX2", -180.0, -360.0, 360.0, 0));
      this.equipOffset = this.shiftSetting(new DoubleValue(this, "EquipOffset", 0.6, 0.0, 1.5, 2));
   }

   private DoubleValue shiftSetting(DoubleValue setting) {
      return setting.visibleWhen(this::isShiftModeSelected);
   }

   public boolean isShiftModeSelected() {
      return this.animationMode != null && "Shift".equals(this.animationMode.getSelectedValue());
   }

   public boolean isShiftAnimation() {
      return this.isToggled() && this.isShiftModeSelected();
   }

   @Override
   public void onEnable() {
   }

   @Override
   public void onDisable() {
   }

   @Override
   public void updateEventSubscriptions() {
   }
}
