From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v2 0/4] media: v4l2-jpeg: fix the segment length handling
 of the DHT, DQT and APP14 parsers
Date: Sat, 05 Dec 2026 09:24:29 +0000
Message-Id: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNyw6CMBBFf4XM2jFt4wNc+R+GRR8DDAFKWqwaw
 r8L+AEuT3LuuTNECkwRbtkMgRJH9sMK6pCBbfRQE7JbGZRQF6mExHTqFLYj1eiaCQO9eHB4NdL
 kQrhCW4J1Ogaq+L1nH+WP49O0ZKettRkNx8mHz/6b5Ob9uUgSJZKrclNIfbaiute95u5ofQ/ls
 ixfKROQzMoAAAA=
X-Change-ID: 20261201-v4l2-jpeg-dht-rewind-7b1b800d9ace
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Mirela Rabulea <mirela.rabulea@nxp.com>, Ming Qian <ming.qian@nxp.com>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462670; l=2145;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=ZJFgVb7hEcLXfOWxmYF1nFsGcu7S35iLMTqOPWljvOU=;
 b=TsfTNTUHuN8qrX03oK0QBw/5IAuaa8Zkp6OkzCmU6gD54CU0FaahMyErx5uW+94oSnzd4Lihx
 Qw2gTrGmzbLCDXb8xZPShFimV6vb5j1R1T8h+fhWee2N9M86A3dz0So
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DHT parser steps back two bytes at the end of every segment, and
neither the DHT nor the DQT parser skips bytes left after the last
table. Philipp Zabel pointed out the right DHT fix and the DQT problem
in his review of v1. The APP14 parser steps back on a segment that is
too short.

1/4: DHT: skip the rest of the segment, reject a table longer than it.
2/4: DQT: require 129 bytes for a table with 16-bit elements.
3/4: DQT: skip the rest of the segment.
4/4: APP14: reject a length below 2, or below 14 in an Adobe segment.

Tested on an Orange Pi Zero2 with the cedrus driver and a JPEG decoder
for it that is not in mainline and uses v4l2_jpeg_parse_header().
Patches 1-3: 14 of 14 cases pass, among them a DHT ending in FF C4 and
DHT and DQT segments with trailing bytes (decoded output identical to
the plain file), and a DHT table longer than its segment (rejected).
This decoder refuses every 16-bit DQT, so 2/4 was checked with the
parser built in userspace: a 16-bit table in a 67-byte segment returns
-EINVAL.
4/4: APP14 segments of length 0 and 1 and Adobe segments of length 8 and
13 are rejected; a full Adobe APP14 file decodes identical to the plain file.

Claude (Anthropic) wrote the patches and the commit messages; I reviewed them and tested as above.

---
Changes in v2:
- 1/4: skip len bytes instead of returning 0 (Philipp); reject a table longer than the segment.
- 2/4, 3/4, 4/4: new.
- Link to v1: https://patch.msgid.link/20261201-v4l2-jpeg-dht-rewind-v1-1-edf8b91a5c0f@gmail.com

---
Arun Iyengar (4):
      media: v4l2-jpeg: do not rewind the stream after Huffman tables
      media: v4l2-jpeg: check the segment length for 16-bit quantization tables
      media: v4l2-jpeg: skip the rest of a quantization table segment
      media: v4l2-jpeg: reject APP14 segments that are too short

 drivers/media/v4l2-core/v4l2-jpeg.c | 14 ++++++++++++--
 1 file changed, 12 insertions(+), 2 deletions(-)
---
base-commit: fd568e1139cc43b39fad1108463d1f7681d82ce2
change-id: 20261201-v4l2-jpeg-dht-rewind-7b1b800d9ace

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

