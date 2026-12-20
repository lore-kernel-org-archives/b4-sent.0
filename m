From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/2] Input: tm2-touchkey - add Samsung Galaxy S6
 (zeroflte) support
Date: Sun, 20 Dec 2026 09:05:03 +0000
Message-Id: <20261220-input-tm2-touchkey-zeroflte-v3-0-bffffa0a47f3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NSw7CIBQAr9KwloQCFtKrmC74PCxqS+Vj1KZ3F
 63LSSYzK0oQPSTUNyuK8PDJh7kCOzTIjGo+A/a2MqKEdi2lBPt5KRnnieIcihmv8MJviMHdMmA
 JTGndso5KjWphieD881c/DTunoi9g8jf5NyLcS93mXUNaJcAmTJPPfUMM1UaAEE4qXv9H21nFh
 CJcVnIgrOUaKEfDtn0AyyX6U8sAAAA=
X-Change-ID: 20261220-input-tm2-touchkey-zeroflte-8e3abb13628b
To: conor+dt@kernel.org, stephan@gerhold.net, krzk+dt@kernel.org, 
 robh@kernel.org, dmitry.torokhov@gmail.com
Cc: devicetree@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757504; l=1368;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=NIg94x+zVO5fdIklrRQn48++kxXRJ/JLGOX3qRHnDyI=;
 b=5logLsrV6lnb/ZVgCUB+UVs+cXyjddR8UUOLbhdL4mman6C3smt9++jyVWgSMq+xVUrDt/MqQ
 QYJELz0ZLZyDX1nZ5wyrTAsz/OLepjz+A27FV+Pjgd18Q04LzabQ5Xu
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Galaxy S6 touchkey controller reports two-bit events per key in
register 0x03. It shares the TM2 power sequence but has no TM2 LED
command interface.

Changes in v3
- Drop the private key state and suspend-time release loop as suggested
  by Dmitry Torokhov. The input core takes care of both.
- Keep the binding unchanged and carry Conor Dooley's Acked-by.
- Rebase on v7.4-rc7.

Previous revision
https://lore.kernel.org/r/20261218-input-tm2-touchkey-zeroflte-v2-0-3fd597b5c092@gmail.com

Changes in v2
- Ignore the reserved two-bit value 0b11 and emit a sync event only
  when the controller reported a valid press or release.

OpenAI Codex assisted with the v3 revision and local validation.
This revision has not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: input: cypress,tm2-touchkey: add cypress,zeroflte-touchkey
      Input: tm2-touchkey - add support for cypress,zeroflte-touchkey

 .../bindings/input/cypress,tm2-touchkey.yaml       |  1 +
 drivers/input/keyboard/tm2-touchkey.c              | 53 ++++++++++++++++++++++
 2 files changed, 54 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-input-tm2-touchkey-zeroflte-8e3abb13628b

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

