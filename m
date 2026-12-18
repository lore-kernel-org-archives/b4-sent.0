From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/2] Input: tm2-touchkey - add Samsung Galaxy S6
 (zeroflte) support
Date: Fri, 18 Dec 2026 15:48:31 +0000
Message-Id: <20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw7CIBAA0Ks0s3YSh/ghXsW4EBzs+IEGBmPb9
 O6iLt/mzVA4Cxc4dDNkfkmRFBvMqgPfn+OVUS7NYNZmR4YsShyqoj4Naqq+v/OIE+cUHspIjtw
 +0MZug4U2DJmDvH/78fR3qe7GXr8lLMsHpuK3Y38AAAA=
X-Change-ID: 20261218-input-tm2-touchkey-zeroflte-1b1b7f1485f8
To: stephan@gerhold.net, robh@kernel.org, krzk+dt@kernel.org, 
 dmitry.torokhov@gmail.com, conor+dt@kernel.org
Cc: linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608911; l=1384;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=hR9H5Hqy+d8VosC05zvdkuosIAaSl2mUn/wFLf+sPt0=;
 b=9DxwxYrAaQ7yX3XAFpcDWEL8kkgEtSe30bvxiJco0UI8mmM6Fhki7PnGId9t54p/ulrD6Qabk
 GFsM4WYpDDTBH8qF6B3uOnVsWAmOs0RlkRPwfQLhfRdMYX1Ux4VxBmo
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

Changes in v2:
- Explicitly match 0b01 (press) and 0b10 (release) in
  tm2_touchkey_report_bitmask() and ignore invalid 0b11 states (such as
  0xff reads during resume) instead of decoding them as phantom key
  presses; also skip input_sync() when no key state changed.
- Link to v1: https://lore.kernel.org/r/20261218-input-tm2-touchkey-zeroflte-v1-0-b3bba093bcc6@gmail.com

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: input: cypress,tm2-touchkey: add cypress,zeroflte-touchkey
      Input: tm2-touchkey - add support for cypress,zeroflte-touchkey

 .../bindings/input/cypress,tm2-touchkey.yaml       |  1 +
 drivers/input/keyboard/tm2-touchkey.c              | 80 +++++++++++++++++++++-
 2 files changed, 80 insertions(+), 1 deletion(-)
---
base-commit: d89398cc2a16cd7ca54eedc5754d632280ea3cd9
change-id: 20261218-input-tm2-touchkey-zeroflte-1b1b7f1485f8

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

