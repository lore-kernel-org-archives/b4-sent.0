From: Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>
Subject: [PATCH v3 0/4] drm: Add Fresco Logic FL2000 USB display driver
Date: Sun, 06 Dec 2026 22:28:36 -0500
Message-Id: <20261206-fl2000-upstream-v3-0-b5988e9788c7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4V0bc3MVAFd+R/GBS1TqOGVFoiG8
 O8CbkiMy5Pcc+4kAnvHQVyjSXgeXXBts4A6RMKUWVOwdPnCgoBiRDhLWxEAyKELveeslsoaYrQ
 AOZ3EYnWerXttxfvjy2HQTzb9mlkXpQt969/b5Yjr7n99RAlSa4wVG00KLreizlx1NG0t1vpIO
 x/x16fFJ0CbJgmkRsPen+f5A+qMlM0AAQAA
X-Change-ID: 20261105-fl2000-upstream-3fc2e1f00d24
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796614117; l=5275;
 i=angelcrispinvaldivia@gmail.com; s=20261106; h=from:subject:message-id;
 bh=qyHpYSZC2ZTfEeQyiGn63B9LxP/VCgdXM8vI0Wmygh4=;
 b=LIbgneXiaCV95DmvmzeGoQnU49Vvs0QBdcxORB1n5rZwhQp9ZPvtUyE/xY1+6178slRitHOyF
 3x+CJa9nfcuCiZWDzxub2fOZ5S/RDjXflhmKLoMsoY8FPy5pAxE9lkG
X-Developer-Key: i=angelcrispinvaldivia@gmail.com; a=ed25519;
 pk=80bQU/p2R0pLIfdfJaB5I/2obI+RxQHondq5DEM0tbg=
X-Endpoint-Received: by B4 Relay for angelcrispinvaldivia@gmail.com/20261106 with auth_id=1425
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series adds a DRM driver for the cheap USB 3.0 to HDMI/VGA
adapters built around the Fresco Logic FL2000DX (USB ID 1d5c:2000),
which today only work with out-of-tree drivers. The HDMI variants pair
it with an ITE IT66121 transmitter on the FL2000's I2C bus.

It started as Artem Mygaiev's out-of-tree fl2000_drm driver (whose
copyright lines are kept), ported to current kernels, fixed on real
hardware and cleaned up for submission. I intend to maintain it: patch 1
adds a MAINTAINERS entry, and I have the hardware to test on.

  1. USB driver, FL2000 register access (regmap) and I2C adapter
  2. IT66121 HDMI transmitter bridge
  3. frame streaming over bulk URBs
  4. the KMS pipeline, with HDMI and the analog VGA output

Thomas, v2 and v3 apply everything from your review of v1 (no cursor
plane, no vblank timer, no EDID cache, XRGB8888 and RGB565 only); I
would be grateful for another look at patch 4.

One open question: the series has its own small IT66121 bridge instead
of reusing ite-it66121.c, which needs a device tree (CONFIG_OF,
of_graph) and a reset GPIO that a USB adapter on a PC does not have. Is a private bridge
acceptable here, or would you rather see ite-it66121 converted to
fwnode?

Tested on x86_64 (amdgpu, GNOME Wayland) with a UGREEN HDMI+VGA
adapter: 1920x1080 on HDMI, 1366x768 on VGA, hot plug, system sleep and
USB resets, on Linux 7.3.5. Unplug, unbind and module removal also ran
under KASAN and lockdep against an emulated device. Each patch builds
with W=1 on drm-misc-next; sparse and checkpatch --strict are clean.

Tool use, as described in Documentation/process/generated-content.rst: I
used an AI coding assistant (Claude Code with Anthropic Claude models)
extensively while preparing this series, for porting, cleanup,
debugging and drafting the commit messages and this letter. I reviewed
the result and tested it on the hardware described above; the
Signed-off-by lines are mine.

---
Changes in v3:
- A USB reset unbinds and binds the driver again, as for gud, udl and
  gm12u320. .pre_reset and .post_reset used the suspend and resume
  helpers, which expect userspace to be frozen: a running compositor
  could race drm_mode_config_reset(), and an error in .post_reset left
  the device without a driver.
- The register helpers return their errors, and the probe, the chip
  setup and resume check them; the mode set logs them.
- Log a failed monitor status read before leaving the bridge guard, as
  the I2C client goes with the USB device.
- Send whole frames after a mode set that keeps the buffers but changes
  the geometry, instead of replaying damage of the old one.
- Report the monitor events that a status read during connector
  detection took, and acknowledge the IT66121 for them.
- Patch 2's commit message no longer says that the EDID is kept.

These come from the Sashiko review of v2. v3 was tested again on the
adapter, on Linux 7.3.5: VGA, HDMI, system sleep and USB resets.

- Link to v2: https://patch.msgid.link/20261111-fl2000-upstream-v2-0-201f87708cb0@gmail.com

Changes in v2:
- Sent as a regular series: v1 was an RFC.
- Everything from Thomas Zimmermann's review of v1: no cursor plane, no
  vblank timer, no EDID cache, XRGB8888 and RGB565 only, mode_fixup, the
  interrupt endpoint polled only once the device is registered.
- Bind through interface 0 and claim the other two, with no component
  framework; the DRM device hangs off the interface.
- Fixes from the Sashiko review of v1 (IT66121 detection, mode limits,
  damage per rectangle, unplug paths, and smaller ones).
- Link to v1: https://patch.msgid.link/20261105-fl2000-upstream-v1-0-bb163ecb2309@gmail.com

---
Angel Gabriel Crispin Valdivia (4):
      drm/fl2000: Add USB driver with register and I2C access
      drm/fl2000: Add ITE IT66121 HDMI transmitter support
      drm/fl2000: Add frame streaming
      drm/fl2000: Add KMS display pipeline

 MAINTAINERS                                  |   7 +
 drivers/gpu/drm/Kconfig                      |   1 +
 drivers/gpu/drm/Makefile                     |   1 +
 drivers/gpu/drm/fl2000/Kconfig               |  19 +
 drivers/gpu/drm/fl2000/Makefile              |  13 +
 drivers/gpu/drm/fl2000/fl2000.h              | 159 +++++
 drivers/gpu/drm/fl2000/fl2000_drm.c          | 940 +++++++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_drv.c          | 217 +++++++
 drivers/gpu/drm/fl2000/fl2000_i2c.c          | 179 +++++
 drivers/gpu/drm/fl2000/fl2000_interrupt.c    | 241 +++++++
 drivers/gpu/drm/fl2000/fl2000_it66121.c      | 801 +++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_it66121.h      |  18 +
 drivers/gpu/drm/fl2000/fl2000_it66121_regs.h | 284 ++++++++
 drivers/gpu/drm/fl2000/fl2000_registers.c    | 334 ++++++++++
 drivers/gpu/drm/fl2000/fl2000_registers.h    | 276 ++++++++
 drivers/gpu/drm/fl2000/fl2000_streaming.c    | 814 +++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_vga.c          | 223 +++++++
 17 files changed, 4527 insertions(+)
---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261105-fl2000-upstream-3fc2e1f00d24

Best regards,
--  
Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>

