From: Mayank Raut <msingh2127@gmail.com>
Date: Sun, 20 Dec 2026 13:22:39 +0000
Subject: [PATCH 1/2] soc: amlogic: meson-gx-socinfo: Add SC2 and S905X4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-sc2-soc-v1-1-0aa7688ec65a@gmail.com>
References: <20261220-sc2-soc-v1-0-0aa7688ec65a@gmail.com>
In-Reply-To: <20261220-sc2-soc-v1-0-0aa7688ec65a@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797772960; l=1003;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=bushgg75THjJhrIEXysTPF87zV9h7uLtHZqMGktZpXU=;
 b=xfN1xKl0I8s8HSo8UDU2tvWVoxyJD0pcw7iKD3B25sDwGJW1bg5pcwz5aH7pC3daMylZVAoWR
 7B65gK3kRmcBXEt/paZgygbqfVlJrMUpWapZ9AjIYd95wEHv3WIQPg4
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the SC2 SoC family (major id 0x32) and its S905X4 package
(package id 0x2), as reported by the chip: "Revision 32:d (2:a)".

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/soc/amlogic/meson-gx-socinfo.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/soc/amlogic/meson-gx-socinfo.c b/drivers/soc/amlogic/meson-gx-socinfo.c
index c20f685e56f9..5e85690c60a6 100644
--- a/drivers/soc/amlogic/meson-gx-socinfo.c
+++ b/drivers/soc/amlogic/meson-gx-socinfo.c
@@ -41,6 +41,7 @@ static const struct meson_gx_soc_id {
 	{ "G12B", 0x29 },
 	{ "SM1", 0x2b },
 	{ "A1", 0x2c },
+	{ "SC2", 0x32 },
 	{ "T7", 0x36 },
 	{ "S4", 0x37 },
 	{ "A5", 0x3c },
@@ -84,6 +85,7 @@ static const struct meson_gx_package_id {
 	{ "S905X3", 0x2b, 0x10, 0x3f },
 	{ "S905D3", 0x2b, 0x30, 0x3f },
 	{ "A113L", 0x2c, 0x0, 0xf8 },
+	{ "S905X4", 0x32, 0x2, 0xf },
 	{ "S805X2", 0x37, 0x2, 0xf },
 	{ "S905Y4", 0x37, 0x3, 0xf },
 	{ "C308L", 0x3d, 0x1, 0xf },

-- 
2.43.0

