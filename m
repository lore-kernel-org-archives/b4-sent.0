From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Mon, 07 Dec 2026 22:04:52 +0300
Subject: [PATCH net-next v11 3/3] MAINTAINERS: Add CS7542 network engine
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-cs7542-ethernet-v11-3-caef8eda49a3@gmail.com>
References: <20261207-b4-cs7542-ethernet-v11-0-caef8eda49a3@gmail.com>
In-Reply-To: <20261207-b4-cs7542-ethernet-v11-0-caef8eda49a3@gmail.com>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Linus Walleij <linusw@kernel.org>
Cc: Philipp Zabel <p.zabel@pengutronix.de>, 
 Hans Ulli Kroll <ulli.kroll@googlemail.com>, 
 Russell King <linux@armlinux.org.uk>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Willem de Bruijn <willemb@google.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796670290; l=843;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=SiG4geUUiiLi0V1NZ79byd1lBikIXd37Qs82HStYriQ=;
 b=Pdjkzqw1tpdFPH26Y6YVmsRZplsankA6/cJ4/tUkPltWBnRa4Ye3NUV3/KTKsfq80wLS59mLy
 zk2UxLYuSxGBaZ1wPtoKxOeVjwc/rQk+S4S4ecqzHzoAoDOVIdxOs3o
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Cover the Ethernet binding and network engine datapath. The shared
global reset provider is maintained separately under global control.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 MAINTAINERS | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 27bfe399c54c..7268b0796edb 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -7213,6 +7213,13 @@ M:	Jaya Kumar <jayakumar.alsa@gmail.com>
 S:	Maintained
 F:	sound/pci/cs5535audio/
 
+CS7542 CORTINA NETWORK ENGINE
+M:	Fil Dunsky <filipp.dunsky@gmail.com>
+L:	netdev@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/net/cortina,cs7542-ethernet.yaml
+F:	drivers/net/ethernet/cortina/cs752x_*
+
 CTU CAN FD DRIVER
 M:	Pavel Pisa <pisa@cmp.felk.cvut.cz>
 M:	Ondrej Ille <ondrej.ille@gmail.com>

-- 
2.53.0

