From: Jakub Ludera <jakub_ludera@tuta.io>
Subject: [PATCH v2 0/3] drm/nouveau: expose accurate read-only PWM
 telemetry on Pascal
Date: Sun, 06 Dec 2026 04:30:01 +0100
Message-Id: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0Jm7Zh2DEVdeQ/DopQCYwIlbQEN4
 e4W3Lt8yfvvrxCsZxvgnq3g7cyB3ZCAThmYTg+tRa4TAwlSkoTCht/YjlII7JbeDTguPZK21dU
 YTVIrSMvR26Qd1Wf54zBVL2vintqNjkN0/nPcznL3/j/MEgUqakRR53lxodsjTlGf2UG5bdsXn
 iWCQcYAAAA=
X-Change-ID: 20261206-fix-gp100-hwmon-pwm-2aeb8cca21a6
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796527802; l=3412;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=Kf4QtaE5Fp3zr2Wnp73FBUz3Zz2ToHSP9la6W8T6S94=;
 b=IyhFeNIU1TMtLE6i32ej7M0h7rIGlvo9k6o4H4wjpkvJQr5kE/z7hn/1uw4VauhkLNmg2rkZt
 Wr8e1H2WiBHAJI+48kC2o5QaLNRMAwffLM4mdQRMaeZf0Qb53ugkPn1
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Pascal GPUs (such as GP106), gp100_therm currently lacks PWM callbacks,
causing nouveau's hwmon interface to fall back to a dummy fan
implementation that reports a hardcoded 100% duty cycle (pwm1 = 255)
while still exposing writable pwm1 and pwm1_enable attributes that fail
with -EINVAL when written because fan management is owned by the PMU.

This series guards thermal fanboost and separates Volta/Turing therm
ops from Pascal, wires up the GM107-compatible PWM callbacks in
gp100_therm so hwmon reports actual hardware fan PWM telemetry on
Pascal, and updates nouveau_hwmon to hide pwm1_enable and expose pwm1
as read-only (0444) when the PMU controls the fan.

Tested on an NVIDIA GeForce GTX 1060 6GB (GP106):
- /sys/class/hwmon/hwmonX/pwm1 now reflects live fan PWM duty cycle
  and has permissions 0444 (-r--r--r--).
- /sys/class/hwmon/hwmonX/pwm1_enable is hidden on PMU-controlled GPUs.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
Changes in v2:
- Add a prerequisite patch guarding NVKM_THERM_THRS_FANBOOST when
  nvkm_pmu_fan_controlled() is true, and defining gv100_therm_new()
  inside gp100.c (as GV100 has no separate implementation file) for
  Volta (GV100) and Turing (TU102-TU117) so Pascal PWM register offsets
  (0x10eb10-0x10eb24) are not applied to Volta+ hardware.
- Drop gt215_therm_fan_sense from gp100_therm since GP10x uses the PMGR
  tachometer interface rather than NV_PDISP_SOR_PWM/0x10eb20, and fix
  the commit message description of nvkm_fantog_create().
- Fall back to NVKM_THERM_CTRL_NONE (0) in nvkm_therm_oneinit() when
  NVKM_THERM_CTRL_AUTO fails, and check nvkm_pmu_fan_controlled() in
  nouveau_pwm_is_visible() instead of mode < 0 so manual fan control
  remains available on legacy GPUs without an internal thermal sensor.
- Thanks to Sashiko AI review for catching these issues in v1.

- Link to v1: https://patch.msgid.link/20261206-fix-gp100-hwmon-pwm-v1-0-62f07d557329@tuta.io

To: Lyude Paul <lyude@redhat.com>
To: Danilo Krummrich <dakr@kernel.org>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org
Cc: nouveau@lists.freedesktop.org
Cc: linux-kernel@vger.kernel.org

---
Jakub Ludera (3):
      drm/nouveau/therm: guard fanboost against PMU control and split gv100_therm
      drm/nouveau/therm/gp100: wire up fan PWM callbacks on Pascal
      drm/nouveau/hwmon: hide pwm1_enable and make pwm1 read-only when PMU controls fan

 drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h |  1 +
 drivers/gpu/drm/nouveau/nouveau_hwmon.c             |  7 ++++++-
 drivers/gpu/drm/nouveau/nvkm/engine/device/base.c   | 12 ++++++------
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c    |  3 ++-
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c   |  8 ++++----
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c   | 20 ++++++++++++++++++++
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h    |  5 +++++
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c    |  4 +++-
 8 files changed, 47 insertions(+), 13 deletions(-)
---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261206-fix-gp100-hwmon-pwm-2aeb8cca21a6

Best regards,
--  
Jakub Ludera <jakub_ludera@tuta.io>

