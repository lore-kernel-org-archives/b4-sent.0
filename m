From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:46:58 -0600
Subject: [PATCH net 3/4] net: ipa: Make room for a full INDICATION_REGISTER
 request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-ipa-four-fixes-v1-3-644f89377e7d@gmail.com>
References: <20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com>
In-Reply-To: <20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472816; l=1739;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=WwlCOuS0ExXAptub9FUN/V8iHPnyDrYgc965PcsSGGY=;
 b=dBRdBrcxjIfjN+FT4nP74equSXQGNwa3SyBDI80jlOxjIFLQWQVqQs8lLZvWVKW06W6LVyQ/W
 QZTvnlFC5stBB4xHptewIqwYzlkjj92llC0vJbPPs8AttJEiD8A95BD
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

The impact is small: it takes a modem that sends more than three of the
fields, and none is known to do so.

Set the maximum to the size of the largest request, as the comment above
it says. This only makes room for valid requests. It does not make
qmi_decode() safe against malformed messages.

Found by reading the code.

Fixes: 6ec7a9c2e8be ("net: ipa: extend the INDICATION_REGISTER request")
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

