From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:48:46 +0200
Subject: [PATCH] Bluetooth: ISO: drain the accept queue of a closed PA sync
 socket
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-24-v1-1-f1e0f48feafb@akamai.com>
X-B4-Tracking: v=1; b=H4sIAC2sM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdIxNdo0QDc0MzQwOTxMRkJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAPufzzxoAAAA
X-Change-ID: 20261228-p-24-2a0716104aac
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Iulia Tanasescu <iulia.tanasescu@nxp.com>
Cc: Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548525; l=1955;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=dnBWP6xCafdMP7MHcy7xWpzCdtHyjCxor5UExp6aCGY=;
 b=M6QX+bayCkZXMD8gmRDfhr7Br4VHYEabz6uHNfvQ8DwTfeFY6LAj2lFejW6XTufH1/yaJSwrR
 Cqth0ClBkY8AKgAQCQ2NX/iOYiViUdwd753aMoWsLrPOxyydCxkjlfT
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A PA sync socket is moved to BT_LISTEN before the BIG sync is
requested, and BIS children are queued on it with only a raw parent
pointer. If the PA sync is lost, iso_chan_del() sets the socket to
BT_CLOSED but leaves the accept queue alone. Closing it then takes the
default branch of __iso_sock_close(), which does not drain the queue,
so the socket is freed while the children still point at it. When the
BIG is lost later, iso_chan_del() on a child uses the freed parent.

Drain the accept queue in the default branch of __iso_sock_close()
too, as is already done for BT_LISTEN.

Found with an AI-assisted code review.

Fixes: fbdc4bc47268 ("Bluetooth: ISO: Use defer setup to separate PA sync and BIG sync")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
Tested on a KASAN kernel in QEMU with an emulated LE controller on
/dev/vhci; not tested on real hardware.
---
 net/bluetooth/iso.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/net/bluetooth/iso.c b/net/bluetooth/iso.c
index b77f62c395e9..6b2a7a52596a 100644
--- a/net/bluetooth/iso.c
+++ b/net/bluetooth/iso.c
@@ -1124,6 +1124,12 @@ static void __iso_sock_close(struct sock *sk)
 		break;
 
 	default:
+		/* A PA sync socket in BT_LISTEN may have been moved to
+		 * BT_CLOSED by iso_chan_del() while BIS children were still
+		 * queued on it. Those children only keep a raw parent
+		 * pointer, so drain them before the socket can be freed.
+		 */
+		iso_sock_flush_accept_q(sk);
 		sock_set_flag(sk, SOCK_ZAPPED);
 		break;
 	}

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-24-2a0716104aac

Best regards,
--  
Shahak Morag <smorag@akamai.com>

