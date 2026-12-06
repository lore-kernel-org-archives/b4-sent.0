From: Jakub Ludera <jakub_ludera@tuta.io>
Subject: [PATCH 0/2] drm/nouveau: expose accurate read-only PWM telemetry
 on Pascal
Date: Sun, 06 Dec 2026 01:16:43 +0100
Message-Id: <20261206-fix-gp100-hwmon-pwm-v1-0-62f07d557329@tuta.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqDMBCF4VeRWXcgmUWQvoq4iOmoU8iFRJuC+
 O6NdvnBOf8BhbNwgWd3QOaPFImhQT86cKsNC6O8moEUGU3K4CxfXJJWCtfqY8BUPZLlqXfOkrY
 G2jNlbrO7Oox/l316s9uuFJznD/biY893AAAA
X-Change-ID: 20261206-fix-gp100-hwmon-pwm-2aeb8cca21a6
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796516212; l=1299;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=Poimq5MI5PJuPJuwtM27wH/m1g2N3OX623UsX/GMBmA=;
 b=b7pmCioN8Grx6V9NmQKFqjF6Vh0rrXtAtcVwpxPd89icFyYNaWAyFmG7JgGRjgvY9H8XNgOWt
 Z7J4FuyuMl1CUqB0JKWuzs8YxJLlrJ98cS+HLUsX8/lME3u9h2KOoY6
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series improves hwmon fan PWM reporting on Pascal GPUs
and aligns sysfs PWM attribute visibility with the hwmon ABI when fan
management is owned by VBIOS/PREOS PMU firmware.

Patch 1 exports the GM107 PWM helpers and wires them into gp100_therm
alongside gt215_therm_fan_sense so Pascal GPUs report their true
hardware PWM duty cycle rather than falling back to the dummy fannil
100% value. Patch 2 updates nouveau_pwm_is_visible() to hide
pwm1_enable (instead of exposing -1) and mark pwm1 read-only when
NVKM_THERM_ATTR_FAN_MODE is unavailable.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
Jakub Ludera (2):
      drm/nouveau/therm/gp100: wire up fan PWM and tachometer callbacks
      drm/nouveau/hwmon: hide pwm1_enable and make pwm1 read-only when fan mode is unavailable

 drivers/gpu/drm/nouveau/nouveau_hwmon.c           | 6 +++++-
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c | 8 ++++----
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c | 5 +++++
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h  | 5 +++++
 4 files changed, 19 insertions(+), 5 deletions(-)
---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261206-fix-gp100-hwmon-pwm-2aeb8cca21a6

Best regards,
--  
Jakub Ludera <jakub_ludera@tuta.io>

