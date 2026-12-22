From: Wais Abawi <info@algorism.eu>
Date: Tue, 22 Dec 2026 22:55:31 +0100
Subject: [meta-oe][PATCH 3/4] opencv4: fix CVE-2026-135290
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opencv-cve-master-b4-v1-3-e6237c264c82@algorism.eu>
References: <20261222-opencv-cve-master-b4-v1-0-e6237c264c82@algorism.eu>
In-Reply-To: <20261222-opencv-cve-master-b4-v1-0-e6237c264c82@algorism.eu>
To: openembedded-devel@lists.openembedded.org
Cc: Khem Raj <khem.raj@oss.qualcomm.com>, Wais Abawi <info@algorism.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976528; l=4468;
 i=info@algorism.eu; s=20261222; h=from:subject:message-id;
 bh=GJAuzXKxE1EGILDZL34wBL3YE5dtsa6XrL5d7c0EOik=;
 b=/gbpRv9OwxHN3bUxVIEaXNcqkQYSSsz7MsPJfoW17MfyqmOpKu4+knJfchKI1DlfGWEg2Plgk
 LYu4dwrILbbBqu7A3VifKlGLgNBcn5xkaMT1BlPQGofxp8+NXBS/Aun
X-Developer-Key: i=info@algorism.eu; a=ed25519;
 pk=/GXOawBxhobKhuFkVIiJsqVg3eMeboj4dpQmP4nWMfU=
X-Endpoint-Received: by B4 Relay for info@algorism.eu/20261222 with auth_id=1969
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

OpenCV through 4.14.0 and 5.0.0 through 5.1.0 contains an infinite loop
vulnerability in YAMLParser::parse that allows attackers to cause denial
of service via crafted YAML dash lines. A line that starts with '-' but
is not '---' after the first document, opened through cv::FileStorage,
hangs the thread at full CPU.

Backport the upstream fix [1] from PR #31041, which reports a parse
error for such a line. It applies to 4.14.0 without changes apart from
line offsets.

Reference:
https://nvd.nist.gov/vuln/detail/CVE-2026-135290

[1] https://github.com/opencv/opencv/commit/ede3313ae7157662b6c038adf758ad409cfedf40

Signed-off-by: Wais Abawi <info@algorism.eu>
---
 .../opencv/opencv4/CVE-2026-135290.patch           | 55 ++++++++++++++++++++++
 meta-oe/recipes-support/opencv/opencv4_4.14.0.bb   |  1 +
 2 files changed, 56 insertions(+)

diff --git a/meta-oe/recipes-support/opencv/opencv4/CVE-2026-135290.patch b/meta-oe/recipes-support/opencv/opencv4/CVE-2026-135290.patch
new file mode 100644
index 0000000000..d7c61355b0
--- /dev/null
+++ b/meta-oe/recipes-support/opencv/opencv4/CVE-2026-135290.patch
@@ -0,0 +1,55 @@
+From 29a31a187daa221ab80537417b3136c199db2b55 Mon Sep 17 00:00:00 2001
+From: Pu Cheng <geekpupu@gmail.com>
+Date: Sun, 22 Nov 2026 03:39:22 +0800
+Subject: [PATCH] core: report an error for a '-' line after the first YAML
+ document
+
+After the first document, YAMLParser::parse() expects the next one to
+start with '---'. A line that starts with an alphanumeric character is
+rejected with "The YAML streams must start with '---', except the first
+one", but a line that starts with '-' and is not '---' is neither
+consumed nor rejected, so the loop that looks for the next document
+never advances and FileStorage::open() does not return.
+
+Report the same parse error for such a line.
+
+CVE: CVE-2026-135290
+Upstream-Status: Backport [https://github.com/opencv/opencv/commit/ede3313ae7157662b6c038adf758ad409cfedf40]
+
+Signed-off-by: Wais Abawi <info@algorism.eu>
+---
+ modules/core/src/persistence_yml.cpp | 2 ++
+ modules/core/test/test_io.cpp        | 7 +++++++
+ 2 files changed, 9 insertions(+)
+
+diff --git a/modules/core/src/persistence_yml.cpp b/modules/core/src/persistence_yml.cpp
+index d926fd0b2e..82123036a3 100644
+--- a/modules/core/src/persistence_yml.cpp
++++ b/modules/core/src/persistence_yml.cpp
+@@ -818,6 +818,8 @@ public:
+                     }
+                     else if( first )
+                         break;
++                    else
++                        CV_PARSE_ERROR_CPP( "The YAML streams must start with '---', except the first one" );
+                 }
+                 else if( cv_isalnum(*ptr) || *ptr=='_')
+                 {
+diff --git a/modules/core/test/test_io.cpp b/modules/core/test/test_io.cpp
+index 3a696a6ef1..a6a7c7ec71 100644
+--- a/modules/core/test/test_io.cpp
++++ b/modules/core/test/test_io.cpp
+@@ -1743,6 +1743,13 @@ TEST(Core_InputOutput, FileStorage_YAML_empty_key)
+     ASSERT_EQ(0, std::remove(fileName.c_str()));
+ }
+ 
++TEST(Core_InputOutput, FileStorage_YAML_dash_line_after_first_document)
++{
++    // a line that starts with '-' but is not '---' after the first document
++    const std::string content = "%YAML:1.0\n---\na: 1\n...\n- 2\n";
++    EXPECT_THROW(FileStorage(content, FileStorage::READ | FileStorage::MEMORY), cv::Exception);
++}
++
+ TEST(Core_InputOutput, FileStorage_write_to_sequence)
+ {
+     const std::vector<std::string> formatExts = { ".yml", ".json", ".xml" };
diff --git a/meta-oe/recipes-support/opencv/opencv4_4.14.0.bb b/meta-oe/recipes-support/opencv/opencv4_4.14.0.bb
index 82c5279ab4..5cf9e92133 100644
--- a/meta-oe/recipes-support/opencv/opencv4_4.14.0.bb
+++ b/meta-oe/recipes-support/opencv/opencv4_4.14.0.bb
@@ -40,6 +40,7 @@ SRC_URI = "git://github.com/opencv/opencv.git;name=opencv;branch=4.x;protocol=ht
            file://0001-Make-ts-module-external.patch \
            file://0008-Do-not-embed-build-directory-in-binaries.patch \
            file://29533.patch \
+           file://CVE-2026-135290.patch \
            "
 SRC_URI:append:riscv64 = " file://0001-Use-Os-to-compile-tinyxml2.cpp.patch;patchdir=contrib"
 SRC_URI:append:aarch64 = " git://gitlab.arm.com/kleidi/kleidicv;branch=main;tag=26.03;destsuffix=${BB_GIT_DEFAULT_DESTSUFFIX}/3rdparty/kleidicv;name=kleidicv;protocol=https"

-- 
2.53.0

