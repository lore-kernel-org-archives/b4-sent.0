From: Mateo Amado Ares <mateoamadoares@gmail.com>
Subject: [PATCH 0/2] media: amd: isp4: fix stream start failure and
 deadlock
Date: Mon, 30 Nov 2026 23:24:28 +0100
Message-Id: <20261130-isp4-start-stream-deadlock-v1-0-9bf5a6647ef9@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywrCMBBG4VcpszaQiUWKryIu0uSvjpe2zEQRS
 t+9UTcHvs1ZyKACo2OzkOItJtNYwbuG0jWOFzjJ1RR8ODDvvRObW2claqlVxKfLiPkxpbvzHdr
 AGT13THUwKwb5/Oan89/26m9I5Xukdd0At4bnfn4AAAA=
X-Change-ID: 20261130-isp4-start-stream-deadlock-08e421deb181
To: Bin Du <bin.du@amd.com>, Nirujogi Pratap <pratap.nirujogi@amd.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Mateo Amado Ares <mateoamadoares@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077480; l=2496;
 i=mateoamadoares@gmail.com; s=20261130; h=from:subject:message-id;
 bh=wenfyPjxejA/1iQ06YM9nab5NhOs7bT+9mfsK+d5SLM=;
 b=u/hamra5akPVkMNH1afTsHPUvqHiZNFT3/7IJTu/YqF6HSE5laltzM+IeeI8J2jYjjCJtvg04
 9KQ1rt8eF7SBA0wNSoCRNaDYTsbkmnQjzkYtADMeEQpzfSLj+5ruaws
X-Developer-Key: i=mateoamadoares@gmail.com; a=ed25519;
 pk=H39pWupQ8AzWlWDq2wp73pvcRDIYI/xM7zPT3ovEvos=
X-Endpoint-Received: by B4 Relay for mateoamadoares@gmail.com/20261130 with auth_id=1706
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On an HP ZBook Ultra G1a (Strix Halo) running 7.3.6, accepting a video
call in Chrome froze the camera until reboot. The hung VIDIOC_STREAMON left
unkillable tasks behind, shutdown could not finish, and the next boot
needed a forced power-off.

Two bugs combined:

- Patch 1: isp4sd_start_stream() calls isp4sd_stop_stream() on its error
  path while already holding ops_mutex, so any stream start failure
  self-deadlocks. Same pattern as the isp4sd_pwron_and_init() fix in
  ef46d80a7015.

- Patch 2: the subdev format is only set by S_FMT and is cleared when a
  stream stops, so a STREAMON without a preceding S_FMT (including a
  STREAMOFF/STREAMON cycle on the same fd) fails with "fail to get out
  prop". This is the failure that hit patch 1's deadlock here.
  The subdev has no device node, so the video node's format is the only
  one userspace can set; patch 2 propagates it on every stream start.
  The alternative, adding .init_state and no longer clearing the format
  in isp4sd_uninit_stream(), is fine with me if you prefer it.

Testing, on the hardware above with the driver rebuilt from v7.3.6
plus these patches:

- A small V4L2 test (S_FMT, REQBUFS, STREAMON, DQBUF, STREAMOFF, then
  STREAMON again without S_FMT) logged the same "fail to get out prop" /
  "fail to setup output" as the original hang. With patch 1 only, the
  second STREAMON returns -EINVAL and the device keeps working. With
  both patches, the second STREAMON streams frames.
- Both patches also build without warnings (W=1, sparse) against
  v7.4-rc4 headers.
- Not tested: an unpatched run of the test, because recovering from the
  hang needs a forced power-off. I can share the test program on request.

I used Claude (an AI assistant) to read the logs and driver source, find
both bugs, and draft the patches, the test and these messages. I
reviewed the changes and ran the tests above myself.

---
Mateo Amado Ares (2):
      media: amd: isp4: fix self-deadlock in isp4sd_start_stream() error path
      media: amd: isp4: propagate the capture format to the subdev on stream start

 drivers/media/platform/amd/isp4/isp4_subdev.c | 15 +++++++++++----
 drivers/media/platform/amd/isp4/isp4_video.c  | 10 ++++++++++
 2 files changed, 21 insertions(+), 4 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261130-isp4-start-stream-deadlock-08e421deb181

Best regards,
--  
Mateo Amado Ares <mateoamadoares@gmail.com>

