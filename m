From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/2] pinctrl: mediatek: add mt6768 support
Date: Wed, 16 Dec 2026 16:03:00 +0200
Message-Id: <20261216-6768-pinctrl-v1-0-aceb5f9fb2fa@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDVpG61yFbGgBiNS0iIScXfF8
 i3+vyCgJwxQJhd4PCjQ4iJEmoAdGzcgoy4aJJdaSKGYzrVhKzm7+ZkZpZAbW7RZziEmq8eezm9
 X1b/D3k5ot/cB9/0AxDwbKXAAAAA=
X-Change-ID: 20261215-6768-pinctrl-855e08c9b470
To: Sean Wang <sean.wang@kernel.org>, 
 Yassine Oudjana <y.oudjana@protonmail.com>, 
 Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Andy Teng <andy.teng@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797429839; l=998;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=nFVe/pwuJoLzBJZ9GdCXs8fxHZPfapuwpbnVlY3OUdI=;
 b=U0pam2Cn3ycVj9oLeC3vg0QmEB5ybeYicHw8Jdg/SLpqXJu7h/PKq68kWQRDI4aWhXFKTgGRe
 xu4agtbWtyZCuNjfxTAbklnqRv0+tTfJog9RHf04kNsntf++4PR118V
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patch series adds support for the mt6768 pin controller. It was
tested on a wide range of pins on Xiaomi Redmi Note 9 and Realme C3
with no failures.

Based on next-20261215 tag.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Roman Vivchar (2):
      dt-bindings: pinctrl: mediatek,mt6779-pinctrl: add mt6768
      pinctrl: mediatek: add mt6768 support

 .../bindings/pinctrl/mediatek,mt6779-pinctrl.yaml  |   33 +
 drivers/pinctrl/mediatek/Kconfig                   |   12 +
 drivers/pinctrl/mediatek/Makefile                  |    1 +
 drivers/pinctrl/mediatek/pinctrl-mt6768.c          |  809 +++++++++
 drivers/pinctrl/mediatek/pinctrl-mtk-mt6768.h      | 1723 ++++++++++++++++++++
 .../dt-bindings/pinctrl/mediatek,mt6768-pinfunc.h  |  958 +++++++++++
 6 files changed, 3536 insertions(+)
---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261215-6768-pinctrl-855e08c9b470

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

