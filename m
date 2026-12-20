From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:04 +0000
Subject: [PATCH v3 1/2] dt-bindings: input: cypress,tm2-touchkey: add
 cypress,zeroflte-touchkey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-input-tm2-touchkey-zeroflte-v3-1-bffffa0a47f3@gmail.com>
References: <20261220-input-tm2-touchkey-zeroflte-v3-0-bffffa0a47f3@gmail.com>
In-Reply-To: <20261220-input-tm2-touchkey-zeroflte-v3-0-bffffa0a47f3@gmail.com>
To: conor+dt@kernel.org, stephan@gerhold.net, krzk+dt@kernel.org, 
 robh@kernel.org, dmitry.torokhov@gmail.com
Cc: devicetree@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757504; l=1099;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=KcKIuj6bsh851iYrVwGfBpLDo5RzKY+pvy2Ggbgzb/4=;
 b=3yOEqRKpzva3/NqaVBzciVHR3jAB/e5IUqPkMqkg5aSKjmuaby1hkt3ry/Cv0Qvmu8roR95Qa
 p4PVUcxNGtxDQDyYxmIxhFKx9aU3jlYqJ6tqWQ+kljnIWy63+S7Gare
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Samsung Galaxy S6 (zeroflte) uses a Cypress capacitive touchkey
controller on I2C with the same register 0x03 status address and power
sequencing as TM2, but with a two-bit-per-key press/release event format
and without the TM2 I2C LED command interface.

Add the "cypress,zeroflte-touchkey" compatible string.

Acked-by: Conor Dooley <conor.dooley@microchip.com>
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

