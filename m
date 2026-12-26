From: Michail Tsapas <pro@tspmi.eu>
Date: Sat, 26 Dec 2026 13:00:10 +0100
Subject: [PATCH] media: uvcvideo: clamp probe defaults before SET_CUR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-uvcvideo-clamp-probe-defaults-v1-1-fae9ebc3627b@tspmi.eu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqDMBAG0KvIrDtQZ6GkVyld5OeLHbAmJDUI4
 t0bunybd1JFUVR6DCcVNK2ato7xNpB/220Ba+gmucs0iky8N980ILFf7SdzLsmBA6Ld129lBJm
 NNyaKc9SPXBD1+P/P13X9AAPy/XtvAAAA
X-Change-ID: 20261226-uvcvideo-clamp-probe-defaults-ed279c99f2bb
To: Hans de Goede <hansg@kernel.org>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>
Cc: linux-media@vger.kernel.org, Mauro Carvalho Chehab <mchehab@kernel.org>, 
 linux-kernel@vger.kernel.org, Michail Tsapas <pro@tspmi.eu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798286444; l=5824;
 i=pro@tspmi.eu; h=from:subject:message-id;
 bh=E56AJfAOUm1iT55Gvfj/pgsehDeVpeYS8lNTsZSKDIo=;
 b=gY4DEly5NWeasggdn3/3hxT4+bLRagIRN7ijfMW++GS3HoFSYRsESQIIYU//7xHXHNYnL4a59
 onAtIOLMjhMDFTFDw4toUEgXJ963TTFAXCCLJP9a5mY6IZ8sHqGvc/r
X-Developer-Key: i=pro@tspmi.eu; a=ed25519;
 pk=+mzSIHIQ5xgMNFLrk4K83SsuCCPqtDIbDpjkpdPjxGg=
X-Endpoint-Received: by B4 Relay for pro@tspmi.eu/default with auth_id=1997
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some UVC devices (observed on Dell UltraSharp WB7022, 413c:c015,
bcdDevice 0821) return bFormatIndex = 0 and dwMaxVideoFrameSize = 0 on
cold attach for both VS_PROBE_CONTROL GET_DEF and GET_CUR.

As already noted in the comment above uvc_video_init(), devices may
report zero format/frame indices. However, uvc_video_init() currently:

1. Echoes the unclamped GET_DEF response (with bFormatIndex = 0) right
   back in SET_CUR(PROBE), causing -EPIPE (-32) stalls on both
   streaming interfaces.
2. Runs uvc_fixup_video_ctrl() inside uvc_get_video_ctrl() before
   clamping bFormatIndex to a valid descriptor format (such as sparse
   bFormatIndex = 3 on the IR interface), so uvc_fixup_video_ctrl()
   returns early on format == NULL and leaves
   stream->ctrl.dwMaxVideoFrameSize == 0.

Extract uvc_video_clamp_probe_ctrl() to clamp out-of-range format/frame
indices and re-run uvc_fixup_video_ctrl() both before SET_CUR(PROBE)
and after GET_CUR(PROBE). Devices returning valid default indices are
unaffected.

Tested on Dell UltraSharp WB7022 (413c:c015, bcdDevice 0821): eliminates
both cold-attach SET_CUR(PROBE) -EPIPE stalls and populates
dwMaxVideoFrameSize (460800 bytes for NV12 640x480 IR) immediately on
attach.

Signed-off-by: Michail Tsapas <pro@tspmi.eu>
---
 drivers/media/usb/uvc/uvc_video.c | 99 +++++++++++++++++++++++++--------------
 1 file changed, 64 insertions(+), 35 deletions(-)

diff --git a/drivers/media/usb/uvc/uvc_video.c b/drivers/media/usb/uvc/uvc_video.c
index a92a986..70f7303 100644
--- a/drivers/media/usb/uvc/uvc_video.c
+++ b/drivers/media/usb/uvc/uvc_video.c
@@ -2214,13 +2214,68 @@ int uvc_video_resume(struct uvc_streaming *stream, int reset)
  *
  * This function is called before registering the device with V4L.
  */
+static int uvc_video_clamp_probe_ctrl(struct uvc_streaming *stream,
+				      struct uvc_streaming_control *probe,
+				      const struct uvc_format **out_format,
+				      const struct uvc_frame **out_frame)
+{
+	const struct uvc_format *format = NULL;
+	const struct uvc_frame *frame = NULL;
+	unsigned int i;
+	bool clamped = false;
+
+	/*
+	 * Check if the default format descriptor exists. Use the first
+	 * available format otherwise.
+	 */
+	for (i = stream->nformats; i > 0; --i) {
+		format = &stream->formats[i - 1];
+		if (format->index == probe->bFormatIndex)
+			break;
+	}
+
+	if (format->nframes == 0) {
+		dev_info(&stream->intf->dev,
+			 "No frame descriptor found for the default format.\n");
+		return -EINVAL;
+	}
+
+	/*
+	 * Zero bFrameIndex might be correct. Stream-based formats (including
+	 * MPEG-2 TS and DV) do not support frames but have a dummy frame
+	 * descriptor with bFrameIndex set to zero. If the default frame
+	 * descriptor is not found, use the first available frame.
+	 */
+	for (i = format->nframes; i > 0; --i) {
+		frame = &format->frames[i - 1];
+		if (frame->bFrameIndex == probe->bFrameIndex)
+			break;
+	}
+
+	if (probe->bFormatIndex != format->index ||
+	    probe->bFrameIndex != frame->bFrameIndex) {
+		probe->bFormatIndex = format->index;
+		probe->bFrameIndex = frame->bFrameIndex;
+		clamped = true;
+	}
+
+	if (clamped)
+		uvc_fixup_video_ctrl(stream, probe);
+
+	if (out_format)
+		*out_format = format;
+	if (out_frame)
+		*out_frame = frame;
+
+	return 0;
+}
+
 int uvc_video_init(struct uvc_streaming *stream)
 {
 	struct uvc_streaming_control *probe = &stream->ctrl;
 	const struct uvc_format *format = NULL;
 	const struct uvc_frame *frame = NULL;
 	struct uvc_urb *uvc_urb;
-	unsigned int i;
 	int ret;
 
 	if (stream->nformats == 0) {
@@ -2239,11 +2294,12 @@ int uvc_video_init(struct uvc_streaming *stream)
 
 	/*
 	 * Set the streaming probe control with default streaming parameters
-	 * retrieved from the device. Webcams that don't support GET_DEF
-	 * requests on the probe control will just keep their current streaming
-	 * parameters.
+	 * retrieved from the device. Clamp invalid format/frame indices (such
+	 * as bFormatIndex == 0 on cold boot) before SET_CUR so devices do not
+	 * stall on their own uninitialized defaults.
 	 */
-	if (uvc_get_video_ctrl(stream, probe, 1, UVC_GET_DEF) == 0)
+	if (uvc_get_video_ctrl(stream, probe, 1, UVC_GET_DEF) == 0 &&
+	    uvc_video_clamp_probe_ctrl(stream, probe, NULL, NULL) == 0)
 		uvc_set_video_ctrl(stream, probe, 1);
 
 	/*
@@ -2271,36 +2327,9 @@ int uvc_video_init(struct uvc_streaming *stream)
 	if (ret < 0)
 		return ret;
 
-	/*
-	 * Check if the default format descriptor exists. Use the first
-	 * available format otherwise.
-	 */
-	for (i = stream->nformats; i > 0; --i) {
-		format = &stream->formats[i-1];
-		if (format->index == probe->bFormatIndex)
-			break;
-	}
-
-	if (format->nframes == 0) {
-		dev_info(&stream->intf->dev,
-			 "No frame descriptor found for the default format.\n");
-		return -EINVAL;
-	}
-
-	/*
-	 * Zero bFrameIndex might be correct. Stream-based formats (including
-	 * MPEG-2 TS and DV) do not support frames but have a dummy frame
-	 * descriptor with bFrameIndex set to zero. If the default frame
-	 * descriptor is not found, use the first available frame.
-	 */
-	for (i = format->nframes; i > 0; --i) {
-		frame = &format->frames[i-1];
-		if (frame->bFrameIndex == probe->bFrameIndex)
-			break;
-	}
-
-	probe->bFormatIndex = format->index;
-	probe->bFrameIndex = frame->bFrameIndex;
+	ret = uvc_video_clamp_probe_ctrl(stream, probe, &format, &frame);
+	if (ret < 0)
+		return ret;
 
 	stream->def_format = format;
 	stream->cur_format = format;

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261226-uvcvideo-clamp-probe-defaults-ed279c99f2bb

Best regards,
-- 
Michail Tsapas <pro@tspmi.eu>

