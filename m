From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] Input: tm2-touchkey - add Samsung Galaxy S6 (zeroflte)
 support
Date: Fri, 18 Dec 2026 15:22:25 +0000
Message-Id: <20261218-input-tm2-touchkey-zeroflte-v1-0-b3bba093bcc6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw6CMBAA0KuQWTsJHdAQr2Jc0DrI+GlJOzUC4
 e5WXb7NWyFxFE5wrFaI/JIkwReYXQVu7P2VUS7FQDUdDJkOxU9ZUZ+EGrIb7zzjwjEMD2VsWmP
 3Xd1Tax2UYYo8yPu3n85/p2xv7PRbwrZ9AIi1CVB/AAAA
X-Change-ID: 20261218-input-tm2-touchkey-zeroflte-341b580a24bc
To: dmitry.torokhov@gmail.com, conor+dt@kernel.org, stephan@gerhold.net, 
 robh@kernel.org, krzk+dt@kernel.org
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-input@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607345; l=1001;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=WFFTDX+NnU/HKom5t5vmluTqgl/puv/U5P1DPSzZi58=;
 b=kl8l6nK69L/80hdlw5cxfTlz+1uyEYUi/kgJsEgygDsa7YT3tAtExBMG40APgo56HAxMLqohu
 vgPffSOmvTZCkovtf8H7cVrVryT3p1brLtsAGchpbzg0enEBWEfot1b
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Samsung Galaxy S6 (zeroflte) boards use a Cypress capacitive touchkey
controller on I2C that shares register 0x03 and the regulator startup
sequence with TM2, but reports two-bit per-key press/release status
fields and omits the TM2 I2C LED control protocol.

This series adds the "cypress,zeroflte-touchkey" binding and extends
the existing tm2-touchkey driver to support it.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: input: cypress,tm2-touchkey: add cypress,zeroflte-touchkey
      Input: tm2-touchkey - add support for cypress,zeroflte-touchkey

 .../bindings/input/cypress,tm2-touchkey.yaml       |  1 +
 drivers/input/keyboard/tm2-touchkey.c              | 70 +++++++++++++++++++++-
 2 files changed, 70 insertions(+), 1 deletion(-)
---
base-commit: 84dcc1f44aec1b253e71cba5bc064595fc9cc14e
change-id: 20261218-input-tm2-touchkey-zeroflte-341b580a24bc

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

