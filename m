From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Wed, 30 Dec 2026 12:37:52 -0600
Subject: [PATCH net v2 3/4] net: ipa: Make room for a full
 INDICATION_REGISTER request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ipa-four-fixes-v2-3-b62d77b7ea6a@gmail.com>
References: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
In-Reply-To: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Manivannan Sadhasivam <mani@kernel.org>, Philipp Weber <kernel@phwe.de>, 
 Amit Bashan <bsnmyt594@gmail.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798655869; l=2130;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=owhXcAL8D0cM1LKxTTKtpMprRqbeTbvlDTDSGdtMCxk=;
 b=kyyumoVhMqx7crlodaJUNyiBsjg8g8yPBDdMn+8/W1Ysp0lI9y+tzcSh1M05yliKW7Ts4pTUt
 2LQVLys2qhXD5WzRZjZAFbBmbnbxm3YNR9b3dEwtTCbRYlXkNUFscYR
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An INDICATION_REGISTER request takes up to 20 bytes since two more
optional fields were added to its description, up from 12. The maximum
size of a message the QMI server receives was left at 8.

qmi_handle_init() makes its receive buffer at least as large as a QRTR
control packet, which is 20 bytes, and the 7 byte QMI header has to fit
as well. That leaves 13 bytes, enough for three of the five optional
fields. A request with more of them is cut off, and as qmi_decode() does
not check that a whole field header is left before it reads one, it can
read a few bytes past the end of the buffer.

No modem is known to send more than three of the fields. But the server
does not check who sent a request, so any local process can send one with
all five through QRTR, without privileges. Philipp Weber tested this in
QEMU, with a simulated GSI, and got this report without the patch and
none with it [1]:

  BUG: KASAN: slab-out-of-bounds in qmi_decode+0x166/0x7f0
  Read of size 2

Set the maximum to the size of the largest request, as the comment above
it says. This only makes room for valid requests. It does not make
qmi_decode() safe against malformed messages.

Found by reading the code.

Fixes: 6ec7a9c2e8be ("net: ipa: extend the INDICATION_REGISTER request")
Cc: stable@vger.kernel.org
Link: https://lore.kernel.org/netdev/20261229113745.322359-1-kernel@phwe.de/ [1]
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/net/ipa/ipa_qmi_msg.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/ipa/ipa_qmi_msg.h b/drivers/net/ipa/ipa_qmi_msg.h
index 1924ac2df..d0fc73e3b 100644
--- a/drivers/net/ipa/ipa_qmi_msg.h
+++ b/drivers/net/ipa/ipa_qmi_msg.h
@@ -34,7 +34,7 @@
 #define IPA_QMI_DRIVER_INIT_COMPLETE_RSP_SZ	7	/* <- server handle */
 
 /* Maximum size of messages we expect the AP to receive (max of above) */
-#define IPA_QMI_SERVER_MAX_RCV_SZ		8
+#define IPA_QMI_SERVER_MAX_RCV_SZ		20
 #define IPA_QMI_CLIENT_MAX_RCV_SZ		25
 
 /* Request message for the IPA_QMI_INDICATION_REGISTER request */

-- 
2.43.0

