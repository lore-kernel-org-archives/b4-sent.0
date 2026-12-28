From: Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>
Subject: [PATCH v4 0/4] drm: Add Fresco Logic FL2000 USB display driver
Date: Mon, 28 Dec 2026 11:46:47 -0500
Message-Id: <20261228-fl2000-upstream-v4-0-57ea7be1f93f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNzQrCMBAE4FcpORvZ3WibevI9xEMTNxrpH0kti
 vTdbfSgKB4H5pu5i8jBcxSb7C4Cjz76rp3DapEJe6raI0t/mLMgoBwR1tLVBADy0schcNVI5Sw
 xOoADrcSs+sDOX5+Lu/0rx4s5sx3STGqcfBy6cHtejph6/9dHlCCNwVyxNaSg3B6bytdL2zUir
 Y/04RF/Pc2eAJ0uCtDWwLdXb0+Q/3qV/tel1lwWWtvi00/T9ACGNBXXQAEAAA==
X-Change-ID: 20261105-fl2000-upstream-3fc2e1f00d24
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798476446; l=7120;
 i=angelcrispinvaldivia@gmail.com; s=20261106; h=from:subject:message-id;
 bh=dySyTGeJuTLrLn1FrpsjhOQR7jpcMXiU4ssPtDZO8+c=;
 b=C5HggxZflmV9+ctIYtvR43JQ9hvmHQz4v/3OIHPCePZ5Un/h6iu3B3XIiBGC7zmSlpxqwv3JE
 6izuj9Lh5/zDuRu6Fc01XRttElzBunKsezjIWskyNQRp+hsGF3GeR8b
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

Thomas, v2 to v4 apply everything from your review of v1 (no cursor
plane, no vblank timer, no EDID cache, XRGB8888 and RGB565 only); I
would be grateful for another look at patch 4.

One open question: the series has its own small IT66121 bridge instead
of reusing ite-it66121.c, which needs a device tree (CONFIG_OF,
of_graph) and a reset GPIO that a USB adapter on a PC does not have.
Is a private bridge acceptable here, or would you rather see
ite-it66121 converted to fwnode?

Tested on x86_64 (amdgpu, GNOME Wayland) with a UGREEN HDMI+VGA
adapter: 1920x1080 on HDMI, 1366x768 on VGA, hot plug, system sleep and
USB resets, on Linux 7.3.11. Unplug, unbind and module removal also ran
under KASAN and lockdep against an emulated device. Each patch builds
with W=1 on drm-misc-next; sparse and checkpatch --strict are clean.

Tool use, as described in Documentation/process/generated-content.rst: I
used an AI coding assistant (Claude Code with Anthropic Claude models)
extensively while preparing this series, for porting, cleanup,
debugging and drafting the commit messages and this letter. I reviewed
the result and tested it on the hardware described above; the
Signed-off-by lines are mine.

---
Changes in v4:
- Patch 1: EDID blocks above 1 read as zeros instead of failing, so the
  core keeps blocks 0 and 1; the probe checks it got interface 0, puts
  it back on altsetting 0 on every error, and sets the chip up before
  the I2C adapter is registered; 10-bit and out-of-range I2C addresses
  are rejected; the register cache is dropped after a software reset,
  and the regmap only covers the registers the driver knows.
- Patch 2: a mutex serialises the IT66121 register sequences; set-up,
  interrupt start and mode set return their errors; the AFE is fired
  after the resets are released; DVI sinks get no packets; every
  interrupt but HPD is masked; the regmap and the other resources live
  on the USB interface instead of the I2C client; a .mode_valid keeps
  HDMI between 25 and 148.5 MHz.
- Patch 3: host controllers without scatter-gather are refused and the
  segments are capped to what the controller maps; XRGB8888 is read as
  little endian; spans are read from 16-byte aligned addresses; a
  commit's damage is converted as one generation; scoped_guard() in the
  URB completion.
- Patch 4: the PLL search tries only the divisors around the ideal one
  (same results, far fewer divisions); modes whose sync widths do not
  fit their register fields are rejected; the bandwidth check covers an
  off-screen plane; suspend and resume error paths fixed; polling is set
  up before registration; fbdev uses RGB565 on high speed.
- Every header and file includes what it uses.

From the Sashiko review of v3, Jie Feng (includes, regmap, EDID) and
Markus Elfring (scoped_guard).

v4 was tested again on the adapter, on Linux 7.3.11: VGA, HDMI, both
at once, system sleep and USB resets.

- Link to v3: https://patch.msgid.link/20261206-fl2000-upstream-v3-0-b5988e9788c7@gmail.com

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

 MAINTAINERS                                  |    7 +
 drivers/gpu/drm/Kconfig                      |    1 +
 drivers/gpu/drm/Makefile                     |    1 +
 drivers/gpu/drm/fl2000/Kconfig               |   19 +
 drivers/gpu/drm/fl2000/Makefile              |   13 +
 drivers/gpu/drm/fl2000/fl2000.h              |  147 ++++
 drivers/gpu/drm/fl2000/fl2000_drm.c          | 1031 ++++++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_drv.c          |  233 ++++++
 drivers/gpu/drm/fl2000/fl2000_i2c.c          |  193 +++++
 drivers/gpu/drm/fl2000/fl2000_interrupt.c    |  249 +++++++
 drivers/gpu/drm/fl2000/fl2000_it66121.c      | 1010 +++++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_it66121.h      |   19 +
 drivers/gpu/drm/fl2000/fl2000_it66121_regs.h |  284 +++++++
 drivers/gpu/drm/fl2000/fl2000_registers.c    |  343 +++++++++
 drivers/gpu/drm/fl2000/fl2000_registers.h    |  276 +++++++
 drivers/gpu/drm/fl2000/fl2000_streaming.c    |  901 ++++++++++++++++++++++
 drivers/gpu/drm/fl2000/fl2000_vga.c          |  231 ++++++
 17 files changed, 4958 insertions(+)
---
base-commit: 5eb3613c6c87bfb44d8c5758d021aee28320622b
change-id: 20261105-fl2000-upstream-3fc2e1f00d24

Best regards,
--  
Angel Gabriel Crispin Valdivia <angelcrispinvaldivia@gmail.com>

