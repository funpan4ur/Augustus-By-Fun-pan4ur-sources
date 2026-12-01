package net.augustus.modules.modes.targetesp;

import java.awt.Color;
import java.awt.image.BufferedImage;
import net.augustus.modules.render.TargetESP;
import net.augustus.render.BufferedImageTextureUtil;
import net.augustus.settings.BooleanValue;
import net.augustus.settings.DoubleValue;
import net.augustus.settings.SettingGroup;
import net.minecraft.client.renderer.GlStateManager;
import net.minecraft.entity.EntityLivingBase;
import net.minecraft.util.MathHelper;
import net.optifine.config.Config;
import net.optifine.shaders.Shaders;
import org.lwjgl.opengl.GL11;

public class CrystalsTargetEspMode extends AbstractColoredTargetEspMode {
   private static final float GOLDEN_RATIO = 0.6180339F;
   private static final double ROTATION_PER_MS = 0.018;
   private static final float RING_RADIUS = 1.5F;
   private static final float MIN_VISIBLE_FADE = 0.01F;
   private static int glowTexture = -1;

   private final DoubleValue speed;
   private final DoubleValue size;
   private final DoubleValue radius;
   private final DoubleValue crystalCount;
   private final DoubleValue crystalWidth;
   private final DoubleValue crystalHeight;
   private final DoubleValue verticalSpread;
   private final DoubleValue yOffset;
   private final DoubleValue tilt;
   private final DoubleValue wave;
   private final DoubleValue waveSpeed;
   private final DoubleValue fadeTime;
   private final BooleanValue throughWalls;
   private final BooleanValue glow;
   private final DoubleValue glowSize;
   private final DoubleValue glowOpacity;
   private final DoubleValue glowPulse;
   private final DoubleValue glowPulseSpeed;
   private final BooleanValue rainbow;
   private final DoubleValue rainbowSpeed;

   private EntityLivingBase lastEntity;
   private float fade;
   private long lastFadeUpdateMs;

   public CrystalsTargetEspMode(TargetESP targetESP, SettingGroup settingGroup) {
      super(targetESP, settingGroup, "Crystals");
      this.speed = new DoubleValue(this.parentModule, "CrystalsSpeed", 1.0, 0.0, 3.0, 2, this.modeSetting)
         .named("Speed")
         .visibleWhen(() -> this.isSelected());
      this.size = new DoubleValue(this.parentModule, "CrystalsSize", 1.0, 0.25, 2.5, 2, this.modeSetting)
         .named("Size")
         .visibleWhen(() -> this.isSelected());
      this.radius = new DoubleValue(this.parentModule, "CrystalsRadius", 1.0, 0.5, 2.5, 2, this.modeSetting)
         .named("Radius")
         .visibleWhen(() -> this.isSelected());
      this.crystalCount = new DoubleValue(this.parentModule, "CrystalsCount", 19.0, 4.0, 32.0, 0, this.modeSetting)
         .named("Count")
         .visibleWhen(() -> this.isSelected());
      this.crystalWidth = new DoubleValue(this.parentModule, "CrystalsWidth", 0.075, 0.02, 0.2, 3, this.modeSetting)
         .named("Width")
         .visibleWhen(() -> this.isSelected());
      this.crystalHeight = new DoubleValue(this.parentModule, "CrystalsHeight", 0.2, 0.05, 0.5, 3, this.modeSetting)
         .named("Height")
         .visibleWhen(() -> this.isSelected());
      this.verticalSpread = new DoubleValue(this.parentModule, "CrystalsSpread", 1.0, 0.2, 2.0, 2, this.modeSetting)
         .named("Spread")
         .visibleWhen(() -> this.isSelected());
      this.yOffset = new DoubleValue(this.parentModule, "CrystalsYOffset", 0.0, -1.5, 1.5, 2, this.modeSetting)
         .named("YOffset")
         .visibleWhen(() -> this.isSelected());
      this.tilt = new DoubleValue(this.parentModule, "CrystalsTilt", 0.0, 0.0, 90.0, 1, this.modeSetting)
         .named("Tilt")
         .visibleWhen(() -> this.isSelected());
      this.wave = new DoubleValue(this.parentModule, "CrystalsWave", 0.08, 0.0, 0.6, 2, this.modeSetting)
         .named("Wave")
         .visibleWhen(() -> this.isSelected());
      this.waveSpeed = new DoubleValue(this.parentModule, "CrystalsWaveSpeed", 1.0, 0.25, 3.0, 2, this.modeSetting)
         .named("WaveSpeed")
         .visibleWhen(() -> this.isSelected());
      this.fadeTime = new DoubleValue(this.parentModule, "CrystalsFadeTime", 220.0, 40.0, 1000.0, 0, this.modeSetting)
         .named("FadeTime")
         .visibleWhen(() -> this.isSelected());
      this.throughWalls = new BooleanValue(this.parentModule, "CrystalsThroughWalls", true, this.modeSetting);
      this.throughWalls.withDisplayName("ThroughWalls");
      this.throughWalls.withVisibility(() -> this.isSelected());
      this.glow = new BooleanValue(this.parentModule, "CrystalsGlow", true, this.modeSetting);
      this.glow.withDisplayName("Glow");
      this.glow.withVisibility(() -> this.isSelected());
      this.glowSize = new DoubleValue(this.parentModule, "CrystalsGlowSize", 1.0, 0.25, 3.0, 2, this.modeSetting)
         .named("GlowSize")
         .visibleWhen(() -> this.isSelected() && this.glow.getValue());
      this.glowOpacity = new DoubleValue(this.parentModule, "CrystalsGlowOpacity", 1.0, 0.1, 2.0, 2, this.modeSetting)
         .named("GlowOpacity")
         .visibleWhen(() -> this.isSelected() && this.glow.getValue());
      this.glowPulse = new DoubleValue(this.parentModule, "CrystalsGlowPulse", 0.35, 0.0, 1.0, 2, this.modeSetting)
         .named("GlowPulse")
         .visibleWhen(() -> this.isSelected() && this.glow.getValue());
      this.glowPulseSpeed = new DoubleValue(this.parentModule, "CrystalsGlowPulseSpeed", 1.0, 0.25, 3.0, 2, this.modeSetting)
         .named("GlowPulseSpeed")
         .visibleWhen(() -> this.isSelected() && this.glow.getValue() && this.glowPulse.getValue() > 0.0);
      this.rainbow = new BooleanValue(this.parentModule, "CrystalsRainbow", false, this.modeSetting);
      this.rainbow.withDisplayName("Rainbow");
      this.rainbow.withVisibility(() -> this.isSelected());
      this.rainbowSpeed = new DoubleValue(this.parentModule, "CrystalsRainbowSpeed", 0.6, 0.1, 3.0, 2, this.modeSetting)
         .named("RainbowSpeed")
         .visibleWhen(() -> this.isSelected() && this.rainbow.getValue());
   }

   @Override
   public void updateEventSubscriptions() {
   }

   @Override
   public void onEnable() {
   }

   @Override
   public void onDisable() {
      this.lastEntity = null;
      this.fade = 0.0F;
      this.lastFadeUpdateMs = 0L;
   }

   @Override
   public void renderTargetEsp(EntityLivingBase entity) {
      this.lastEntity = entity;
      this.updateFade(true);
      if (this.fade > MIN_VISIBLE_FADE) {
         this.renderCrystals(entity, this.fade);
      }
   }

   @Override
   public boolean hasLingeringRender() {
      return this.lastEntity != null && this.fade > MIN_VISIBLE_FADE;
   }

   @Override
   public void renderLingering() {
      this.updateFade(false);
      if (this.lastEntity != null && this.fade > MIN_VISIBLE_FADE) {
         this.renderCrystals(this.lastEntity, this.fade);
      } else {
         this.lastEntity = null;
      }
   }

   private void updateFade(boolean visible) {
      long now = System.currentTimeMillis();
      if (this.lastFadeUpdateMs == 0L) {
         this.lastFadeUpdateMs = now;
      }

      float deltaMs = (float)Math.min(now - this.lastFadeUpdateMs, 100L);
      this.lastFadeUpdateMs = now;
      float fadeDuration = Math.max(1.0F, (float)this.fadeTime.getValue());
      float step = deltaMs / fadeDuration;
      this.fade = visible ? Math.min(1.0F, this.fade + step) : Math.max(0.0F, this.fade - step);
   }

   private int getCrystalCount() {
      return Math.max(4, (int)Math.round(this.crystalCount.getValue()));
   }

   private void renderCrystals(EntityLivingBase entity, float fade) {
      int color = this.getTargetColor(entity);
      float colorAlpha = (float)(color >>> 24 & 0xFF) / 255.0F;
      float alpha = fade * colorAlpha;
      if (alpha <= 0.001F) {
         return;
      }

      double x = (double)this.getInterpolatedRenderX(entity);
      double y = (double)this.getInterpolatedRenderY(entity);
      double z = (double)this.getInterpolatedRenderZ(entity);

      int red = color >> 16 & 0xFF;
      int green = color >> 8 & 0xFF;
      int blue = color & 0xFF;
      long now = System.currentTimeMillis();
      if (this.rainbow.getValue()) {
         float hue = (float)((double)now * 5.0E-5 * this.rainbowSpeed.getValue() % 1.0);
         int rainbowColor = Color.HSBtoRGB(hue, 0.8F, 1.0F);
         red = rainbowColor >> 16 & 0xFF;
         green = rainbowColor >> 8 & 0xFF;
         blue = rainbowColor & 0xFF;
      }

      int crystalAlpha = MathHelper.clamp_int((int)(alpha * 255.0F), 0, 255);
      int topColor = crystalAlpha << 24 | Math.min(255, red + 60) << 16 | Math.min(255, green + 60) << 8 | Math.min(255, blue + 60);
      int sideColor1 = crystalAlpha << 24 | Math.min(255, red + 30) << 16 | Math.min(255, green + 30) << 8 | Math.min(255, blue + 30);
      int sideColor2 = crystalAlpha << 24 | red << 16 | green << 8 | blue;
      int bottomColor = crystalAlpha << 24 | Math.max(0, red - 30) << 16 | Math.max(0, green - 30) << 8 | Math.max(0, blue - 30);

      int count = this.getCrystalCount();
      float step = 360.0F / (float)count;
      float crystalScale = (float)this.size.getValue();
      float halfWidth = (float)this.crystalWidth.getValue() * crystalScale;
      float halfHeight = (float)this.crystalHeight.getValue() * crystalScale;
      float ringRadius = entity.width * RING_RADIUS * (float)this.radius.getValue();
      float ringScale = 1.2F - 0.5F * fade;
      double rotation = (double)now * ROTATION_PER_MS * this.speed.getValue() % 360.0;
      float entityHeight = entity.height * (float)this.verticalSpread.getValue();
      float yOffsetValue = (float)this.yOffset.getValue();
      float waveValue = (float)this.wave.getValue();
      float waveSpeedValue = (float)this.waveSpeed.getValue();
      float tiltValue = (float)this.tilt.getValue();

      GlStateManager.pushMatrix();
      GlStateManager.translate(x, y + (double)yOffsetValue, z);
      GlStateManager.enableBlend();
      GlStateManager.tryBlendFuncSeparate(770, 771, 1, 0);
      GlStateManager.disableTexture2D();
      if (Config.isShaderPackLoaded()) {
         Shaders.disableTexture2D();
      }

      GlStateManager.disableCull();
      GlStateManager.depthMask(false);
      if (!this.throughWalls.getValue()) {
         GlStateManager.enableDepth();
      }

      float[] cornersX = new float[]{halfWidth, 0.0F, -halfWidth, 0.0F};
      float[] cornersZ = new float[]{0.0F, halfWidth, 0.0F, -halfWidth};

      for (int index = 0; index < count; index++) {
         double radians = Math.toRadians((double)((float)index * step) + rotation);
         double offsetX = Math.sin(radians) * (double)ringRadius * (double)ringScale;
         double offsetZ = Math.cos(radians) * (double)ringRadius * (double)ringScale;
         double offsetY = (double)entityHeight * ((double)index * (double)GOLDEN_RATIO % 1.0);
         if (waveValue > 0.0F) {
            offsetY += (double)waveValue * Math.sin((double)now * 0.001 * (double)waveSpeedValue + (double)index * 0.9);
         }

         double length = Math.sqrt(offsetX * offsetX + offsetZ * offsetZ);

         GlStateManager.pushMatrix();
         GlStateManager.translate(offsetX, offsetY, offsetZ);
         if (length > 1.0E-4) {
            GL11.glRotated(90.0, -offsetZ / length, 0.0, offsetX / length);
         }

         if (tiltValue != 0.0F) {
            GL11.glRotated((double)tiltValue, 1.0, 0.0, 0.0);
         }

         GL11.glBegin(GL11.GL_TRIANGLES);

         for (int i = 0; i < 4; i++) {
            int next = (i + 1) % 4;
            setColor(i % 2 == 0 ? topColor : sideColor1);
            GL11.glVertex3f(0.0F, halfHeight, 0.0F);
            GL11.glVertex3f(cornersX[i], 0.0F, cornersZ[i]);
            GL11.glVertex3f(cornersX[next], 0.0F, cornersZ[next]);
         }

         for (int i = 0; i < 4; i++) {
            int next = (i + 1) % 4;
            setColor(i % 2 == 0 ? bottomColor : sideColor2);
            GL11.glVertex3f(0.0F, -halfHeight, 0.0F);
            GL11.glVertex3f(cornersX[next], 0.0F, cornersZ[next]);
            GL11.glVertex3f(cornersX[i], 0.0F, cornersZ[i]);
         }

         GL11.glEnd();
         GlStateManager.popMatrix();
      }

      if (this.glow.getValue()) {
         this.renderGlow(rotation, ringRadius, ringScale, entityHeight, alpha, red, green, blue, crystalScale);
      }

      GlStateManager.popMatrix();
      if (!this.throughWalls.getValue()) {
         GlStateManager.disableDepth();
      }

      GlStateManager.enableCull();
      GlStateManager.depthMask(true);
      GlStateManager.tryBlendFuncSeparate(770, 771, 1, 0);
      GlStateManager.disableBlend();
      GlStateManager.resetColor();
   }

   private void renderGlow(
      double rotation, float ringRadius, float ringScale, float entityHeight, float alpha, int red, int green, int blue, float crystalScale
   ) {
      GlStateManager.enableTexture2D();
      if (Config.isShaderPackLoaded()) {
         Shaders.enableTexture2D();
      }

      GlStateManager.bindTexture(getGlowTexture());
      GlStateManager.tryBlendFuncSeparate(770, 1, 1, 0);

      long now = System.currentTimeMillis();
      int count = this.getCrystalCount();
      float step = 360.0F / (float)count;
      float waveValue = (float)this.wave.getValue();
      float waveSpeedValue = (float)this.waveSpeed.getValue();
      float pulseAmount = (float)this.glowPulse.getValue();
      float pulsePhase = pulseAmount > 0.0F
         ? (float)Math.sin((double)now * 0.001 * (double)this.glowPulseSpeed.getValue())
         : 0.0F;
      float radiusPulse = 1.0F + 0.25F * pulseAmount * pulsePhase;
      float alphaPulse = 1.0F + 0.75F * pulseAmount * pulsePhase;
      float glowRadius = 0.3F * alpha * (float)this.glowSize.getValue() * crystalScale * radiusPulse;
      int glowAlpha = MathHelper.clamp_int((int)(alpha * 160.0F * (float)this.glowOpacity.getValue() * alphaPulse), 0, 255);
      float viewY = mc.getRenderManager().playerViewY;
      float viewX = mc.getRenderManager().playerViewX;
      if (mc.gameSettings.thirdPersonView == 2) {
         viewX = -viewX;
      }

      for (int index = 0; index < count; index++) {
         double radians = Math.toRadians((double)((float)index * step) + rotation);
         double offsetX = Math.sin(radians) * (double)ringRadius * (double)ringScale;
         double offsetZ = Math.cos(radians) * (double)ringRadius * (double)ringScale;
         double offsetY = (double)entityHeight * ((double)index * (double)GOLDEN_RATIO % 1.0);
         if (waveValue > 0.0F) {
            offsetY += (double)waveValue * Math.sin((double)now * 0.001 * (double)waveSpeedValue + (double)index * 0.9);
         }

         GlStateManager.pushMatrix();
         GlStateManager.translate(offsetX, offsetY, offsetZ);
         GlStateManager.rotate(-viewY, 0.0F, 1.0F, 0.0F);
         GlStateManager.rotate(viewX, 1.0F, 0.0F, 0.0F);
         setColor(glowAlpha << 24 | red << 16 | green << 8 | blue);

         GL11.glBegin(GL11.GL_QUADS);
         GL11.glTexCoord2f(0.0F, 1.0F);
         GL11.glVertex3f(-glowRadius, glowRadius, 0.0F);
         GL11.glTexCoord2f(1.0F, 1.0F);
         GL11.glVertex3f(glowRadius, glowRadius, 0.0F);
         GL11.glTexCoord2f(1.0F, 0.0F);
         GL11.glVertex3f(glowRadius, -glowRadius, 0.0F);
         GL11.glTexCoord2f(0.0F, 0.0F);
         GL11.glVertex3f(-glowRadius, -glowRadius, 0.0F);
         GL11.glEnd();

         GlStateManager.popMatrix();
      }

      GlStateManager.disableTexture2D();
      if (Config.isShaderPackLoaded()) {
         Shaders.disableTexture2D();
      }

      GlStateManager.tryBlendFuncSeparate(770, 771, 1, 0);
   }

   private static void setColor(int argb) {
      GlStateManager.color(
         (float)(argb >> 16 & 0xFF) / 255.0F, (float)(argb >> 8 & 0xFF) / 255.0F, (float)(argb & 0xFF) / 255.0F, (float)(argb >>> 24) / 255.0F
      );
   }

   private static int getGlowTexture() {
      if (glowTexture == -1) {
         int textureSize = 64;
         BufferedImage image = new BufferedImage(textureSize, textureSize, BufferedImage.TYPE_INT_ARGB);
         float center = (float)(textureSize - 1) / 2.0F;

         for (int pixelY = 0; pixelY < textureSize; pixelY++) {
            for (int pixelX = 0; pixelX < textureSize; pixelX++) {
               float distanceX = ((float)pixelX - center) / center;
               float distanceY = ((float)pixelY - center) / center;
               float distance = (float)Math.sqrt((double)(distanceX * distanceX + distanceY * distanceY));
               float value = MathHelper.clamp_float(1.0F - distance, 0.0F, 1.0F);
               value *= value;
               int alpha = (int)(value * 255.0F);
               image.setRGB(pixelX, pixelY, alpha << 24 | 0xFFFFFF);
            }
         }

         glowTexture = BufferedImageTextureUtil.uploadTexture(image);
      }

      return glowTexture;
   }
}
