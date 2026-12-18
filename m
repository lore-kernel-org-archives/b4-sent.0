From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:48:32 +0000
Subject: [PATCH v2 1/2] dt-bindings: input: cypress,tm2-touchkey: add
 cypress,zeroflte-touchkey
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-input-tm2-touchkey-zeroflte-v2-1-3fd597b5c092@gmail.com>
References: <20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com>
In-Reply-To: <20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com>
To: stephan@gerhold.net, robh@kernel.org, krzk+dt@kernel.org, 
 dmitry.torokhov@gmail.com, conor+dt@kernel.org
Cc: linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608911; l=1046;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=O1XOXHws8IfIPad9z/MOdaBbKOJWM4SuCnUm6XvbPVA=;
 b=fY4nVpUGdtyyUuE5lzl3AvxmW7yNLyBwRnOgCnY0BL57YUx06o872Kj5BoAotrSJ8e/5d+6Yq
 ElZeYMRIyNZAtnm1pfYlc+R+MN+SCJt91Q5ta+rZ3lEJ4tTJ6A4pDzX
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

