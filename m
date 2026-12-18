From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:22:26 +0000
Subject: [PATCH 1/2] dt-bindings: input: cypress,tm2-touchkey: add
 cypress,zeroflte-touchkey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-input-tm2-touchkey-zeroflte-v1-1-b3bba093bcc6@gmail.com>
References: <20261218-input-tm2-touchkey-zeroflte-v1-0-b3bba093bcc6@gmail.com>
In-Reply-To: <20261218-input-tm2-touchkey-zeroflte-v1-0-b3bba093bcc6@gmail.com>
To: dmitry.torokhov@gmail.com, conor+dt@kernel.org, stephan@gerhold.net, 
 robh@kernel.org, krzk+dt@kernel.org
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-input@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607345; l=1046;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=O1XOXHws8IfIPad9z/MOdaBbKOJWM4SuCnUm6XvbPVA=;
 b=YZJc777orXWBC15C1onVLIMmG6b5rbffhw6LPaAtQhaCrP4kI1pdk984ppDL4DNmbkEHNvhOI
 T68feCKumygAjgEKFCjxtfaYJj/uc8Jy7cJ0GWOJJ2RWzJ+Mg/nxvaM
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Samsung Galaxy S6 (zeroflte) uses a Cypress capacitive touchkey
controller on I2C with the same register 0x03 status address and power
sequencing as TM2, but with a two-bit-per-key press/release event format
and without the TM2 I2C LED command interface.

Add the "cypress,zeroflte-touchkey" compatible string.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 Documentation/devicetree/bindings/input/cypress,tm2-touchkey.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/input/cypress,tm2-touchkey.yaml b/Documentation/devicetree/bindings/input/cypress,tm2-touchkey.yaml
index 52dca8b..949a134 100644
--- a/Documentation/devicetree/bindings/input/cypress,tm2-touchkey.yaml
+++ b/Documentation/devicetree/bindings/input/cypress,tm2-touchkey.yaml
@@ -23,6 +23,7 @@ properties:
       - cypress,tm2-touchkey
       - cypress,midas-touchkey
       - cypress,aries-touchkey
+      - cypress,zeroflte-touchkey
       - coreriver,tc360-touchkey
 
   reg:

-- 
2.56.1

