From: He Xin <hexin@hexin.host>
Subject: [PATCH v2 0/2] iio: accel: stk8ba50: support mount matrix
Date: Wed, 09 Dec 2026 18:19:05 +0800
Message-Id: <20261209-stk8ba50-mm-v2-0-15588f022d0b@hexin.host>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1XMQQ6DIBCF4auYWZcGUNF21Xs0LigOZdIoBgixM
 d691KSLLv+XvG+DiIEwwrXaIGCmSH4uIU8VGKfnJzIaS4PkUgnJOxbTq3/olrNpYo1oFarLqNF
 oKI8loKX10O5DaUcx+fA+8Cy+68/p/5wsmGBom67m0taGm5vDleaz8zHBsO/7BwVaLYCnAAAA
X-Change-ID: 20261207-stk8ba50-mm-4156e69daeca
To: linux-iio@vger.kernel.org
Cc: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, He Xin <hexin@hexin.host>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796811562; l=906;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=PFyWpLlXEeExEevoRtUJh0h2nbHFlg1nZOC2GlVzAEo=;
 b=etPhjmx3HcC4eLShxHLyg6e7hDZNiouWLDSgyFbXvdPI3RSmJBci/r/375Isb4MoTyuDlKuvD
 oOrpwZ50ROACc2WkFx+X85VAScC6WdhS12WvqZ9M4Xgvpazj0K5ru6N
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Split out of the 18-driver series at Jonathan's request, so the platform
that needs it today is not held up by the generic handling of the mount
matrix in the IIO core.

Changes in v2:
 - shorten the note about the firmware to the brief form Jonathan asked
   for, and move the remark about the other drivers below the cut
 - introduce the local device pointer in the first patch, and convert the
   remaining uses in probe in a second patch

Signed-off-by: He Xin <hexin@hexin.host>
---
He Xin (2):
      iio: accel: stk8ba50: support mount matrix
      iio: accel: stk8ba50: use a local device pointer

 drivers/iio/accel/stk8ba50.c | 42 +++++++++++++++++++++++++++++++++---------
 1 file changed, 33 insertions(+), 9 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261207-stk8ba50-mm-4156e69daeca

Best regards,
-- 
He Xin <hexin@hexin.host>

