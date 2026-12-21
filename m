From: Peng Shun <pengshun2007@gmail.com>
Date: Mon, 21 Dec 2026 16:35:01 +0800
Subject: [PATCH v2 2/3] can: flexcan: document SpacemiT K3 hardware
 features
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-k3-flexcan-v2-2-1fbf9acd43e6@gmail.com>
References: <20261221-k3-flexcan-v2-0-1fbf9acd43e6@gmail.com>
In-Reply-To: <20261221-k3-flexcan-v2-0-1fbf9acd43e6@gmail.com>
To: Marc Kleine-Budde <mkl@pengutronix.de>, Yixun Lan <dlan@kernel.org>
Cc: Vincent Mailhol <mailhol@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 linux-can@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org, 
 spacemit@lists.linux.dev, Liu Changjie <liucj1228@outlook.com>, 
 Peng Shun <pengshun2007@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797842107; l=1422;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=Vba62CkUghSIWDOV3dJaPlnmBGZgkXcLX2zYqgJJAvA=;
 b=D0AWFw787kXZ0GyqJZdLGR7xnJNqiK9Oy8IdLLOlN3hz57KlqEpHKo9qxT1mMaQwj0Q+Z5oLf
 zKnil60/QxUBdqjKYNjz0SV7XpJ6nNq8fnQBr1JeWd1Hi8iP9+StcOJ
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The K3 user manual describes 128 message buffers with an 8-byte
payload, memory error detection and correction, and CAN FD support.

On a K3 BS01DCMA, CAN0 received 100 standard and 100 extended RTR
frames in internal loopback using an RX mailbox with SocketCAN
local echo disabled. Leave the warning and error-passive interrupt
fields unknown until the interrupt routing is confirmed.

Link: https://github.com/spacemit-com/docs-chip/blob/ac1d1b2c32f9aa82131684c261f76d834a5ca408/en/key_stone/k3/k3_docs/k3_usermanual/14_connectivity/can_fd.md
Signed-off-by: Peng Shun <pengshun2007@gmail.com>
---
 drivers/net/can/flexcan/flexcan.h | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/can/flexcan/flexcan.h b/drivers/net/can/flexcan/flexcan.h
index 36cf746f93b1..fa0c230704d6 100644
--- a/drivers/net/can/flexcan/flexcan.h
+++ b/drivers/net/can/flexcan/flexcan.h
@@ -33,6 +33,7 @@
  *  LS1021A FlexCAN2  03.00.04.00     no       yes        no       no       yes           no     64
  *  LX2160A FlexCAN3  03.00.23.00     no       yes        no      yes       yes          yes     64
  *    K1    ?         ?                ?       yes        no      yes       yes          yes    128
+ *    K3    ?         ?                ?         ?         ?      yes       yes          yes    128
  *
  * Some SOCs do not have the RX_WARN & TX_WARN interrupt line connected.
  */

-- 
2.56.1

