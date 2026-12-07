From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 14:08:24 +0000
Subject: [PATCH] ALSA: usx2y: Kill submitted URBs when usb_stream_start()
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-usx2y-stream-start-v1-1-b1e1d8344ea6@gmail.com>
X-B4-Tracking: v=1; b=H4sIANe9FmsC/yXMywqDQAyF4VeRrB0YU2/4KuJi1LRG8EIyFkV89
 451dfgW5z9BSZgUqugEoS8rL3NAEkfQDW7+kOE+GNBinqAtzKY7Hka9kJvCOPEme6UFIdo+T0s
 Ix1Xozfs/WjePdWtH6vxdguv6AYBGB812AAAA
X-Change-ID: 20261207-usx2y-stream-start-5347e220d648
To: tiwai@suse.com, perex@perex.cz
Cc: linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796652504; l=2097;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=JMfJ0YYj2VmoAnGdBNlcKDhpOqTaAUbiXEOxE1tbi7U=;
 b=I+SAv2OfS0kR3CYQIJwFMvkYJugbM2wiBWzOGOCwcdHm3rhY5KkrN663m47Jqo7Dj0cSQPgV4
 vCw10TOfSsMCm2MNJA6YgOsj+qVO/J1HXx6qKrGTY5aNOZgEGsY8Z+x
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

usb_stream_start() can return an error after it has submitted URBs:
when a later submission fails, or when the stream does not become
ready before the timeout. On these paths the submitted URBs and their
startup completion handlers stay active.

us122l_start() cleans up a failed start with us122l_stop(), but
snd_us122l_resume() returns the error without stopping the stream, so
a failed resume can leave the submitted URBs queued.

Call usb_stream_stop() on both error paths to kill the submitted URBs
and go back to the stopped state, as the retry path in the same
function already does.

Found with a static analysis tool and checked by hand.

Fixes: 030a07e44129 ("ALSA: Add USB US122L driver")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have US-122L
hardware.
---
 sound/usb/usx2y/usb_stream.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/sound/usb/usx2y/usb_stream.c b/sound/usb/usx2y/usb_stream.c
index 15e01c77567c..19708f9482bb 100644
--- a/sound/usb/usx2y/usb_stream.c
+++ b/sound/usb/usx2y/usb_stream.c
@@ -708,14 +708,14 @@ int usb_stream_start(struct usb_stream_kernel *sk)
 			dev_err(&sk->dev->dev,
 				"%s: usb_submit_urb(sk->inurb[%i]) returned %i\n",
 				__func__, u, err);
-			return err;
+			goto stop;
 		}
 		err = usb_submit_urb(outurb, GFP_ATOMIC);
 		if (err < 0) {
 			dev_err(&sk->dev->dev,
 				"%s: usb_submit_urb(sk->outurb[%i]) returned %i\n",
 				__func__, u, err);
-			return err;
+			goto stop;
 		}
 
 		if (inurb->start_frame != outurb->start_frame) {
@@ -750,7 +750,14 @@ int usb_stream_start(struct usb_stream_kernel *sk)
 		}
 	}
 
-	return s->state == usb_stream_ready ? 0 : -EFAULT;
+	if (s->state == usb_stream_ready)
+		return 0;
+
+	err = -EFAULT;
+stop:
+	/* kill the URBs that were already submitted */
+	usb_stream_stop(sk);
+	return err;
 }
 
 



