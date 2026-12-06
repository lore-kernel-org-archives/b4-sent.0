From: Andrea Mastellone <artu72@gmail.com>
Date: Sun, 06 Dec 2026 21:42:12 +0100
Subject: [PATCH] Bluetooth: L2CAP: Accept LE Flow Control Credit with
 identifier 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-l2cap-le-credits-ident0-v1-1-d63fb9b98ee0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrCMBAF0KsMf92BJNpachVxEZKvDpRYklKE0
 rsLvgO8A53N2BHlQONu3T4VUfwgyO9UX1QriILgwuSDm3QJOa26UHNjsa2rFdbN6XwdL3TjfPM
 5YRCsjU/7/uf74zx/GSCGJGkAAAA=
X-Change-ID: 20261206-l2cap-le-credits-ident0-8453e05871ca
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Andrea Mastellone <artu72@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796589732; l=2679;
 i=artu72@gmail.com; s=20261206; h=from:subject:message-id;
 bh=ekH8FAYttxN2Hr2DoWHgJ7o5FGAjj2YuMVFhMXcXbF4=;
 b=/0F5bdXnX1hZGgqt38XRgTB/VbLTWGHX8WdVfmvAYk8XqkvvorsxoO2nNj5IXJjClGOR/fVyE
 BRNQJYsicDFDcu81FnP86JxVddZa8JJT0xp2zJ7e8wrqRQhzLdhHZfn
X-Developer-Key: i=artu72@gmail.com; a=ed25519;
 pk=jWLAt9/65Fgvz8ecvhTzVp77J6wfTvGJvODuF5MRSTo=
X-Endpoint-Received: by B4 Relay for artu72@gmail.com/20261206 with auth_id=1772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some devices let the identifier of their LE signalling commands wrap
from 0xff to 0x00. Cochlear Nucleus 7 and Nucleus 8 sound processors
do so while streaming over ASHA: they return credits with an LE Flow
Control Credit packet (2 credits every 40 ms), so one packet in 256,
about every 10 seconds, has identifier 0x00.

l2cap_le_sig_channel() drops any command with identifier 0x00 as
corrupted. For LE Flow Control Credit this silently loses the credits:
the host sends fewer packets than the device expects, and after a few
lost packets tx_credits stays at 0, the channel is suspended for good
and send() returns -EAGAIN while the device believes it has granted
credits. The audio stream stalls within minutes.

Identifier 0x00 is not valid, but LE Flow Control Credit has no
response, so the identifier is not needed to process it. The Android
Bluetooth stack does not check the identifier of LE signalling commands
at all, which is why these devices work with phones.

Accept identifier 0x00 for L2CAP_LE_CREDITS only; other commands are
still dropped.

Tested with an Intel AX210 streaming to both processors. On 7.3.6,
every credit packet that the kernel did not apply (17 of 4231 and 19
of 4842, traced with bpftrace) had identifier 0x00, and a channel
stalled after a lost packet. With this patch on 7.3.7, all 8178 and
8160 credit packets of a 5 minute stream were applied, including 31
and 30 with identifier 0x00, and no stall occurred.

Fixes: fad5fc89594d ("Bluetooth: Add LE flow control discipline")
Signed-off-by: Andrea Mastellone <artu72@gmail.com>
---
 net/bluetooth/l2cap_core.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/net/bluetooth/l2cap_core.c b/net/bluetooth/l2cap_core.c
index edbfb775a..8782ae0dc 100644
--- a/net/bluetooth/l2cap_core.c
+++ b/net/bluetooth/l2cap_core.c
@@ -6214,7 +6214,13 @@ static inline void l2cap_le_sig_channel(struct l2cap_conn *conn,
 
 	BT_DBG("code 0x%2.2x len %d id 0x%2.2x", cmd->code, len, cmd->ident);
 
-	if (len != skb->len || !cmd->ident) {
+	/* Identifier 0x00 is invalid, but some devices let their identifier
+	 * counter wrap to it. LE Flow Control Credit has no response, so the
+	 * identifier is not needed to process it, and dropping the packet
+	 * loses the credits, which eventually stalls the channel.
+	 */
+	if (len != skb->len ||
+	    (!cmd->ident && cmd->code != L2CAP_LE_CREDITS)) {
 		BT_DBG("corrupted command");
 		goto drop;
 	}

---
base-commit: 2892a50b803affec7150e401867f729e9ae17169
change-id: 20261206-l2cap-le-credits-ident0-8453e05871ca

Best regards,
-- 
Andrea Mastellone <artu72@gmail.com>

