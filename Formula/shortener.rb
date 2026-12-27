class Shortener < Formula
  desc "Simple URL shortener"
  homepage "https://github.com/ZhongRuoyu/shortener"
  url "https://github.com/ZhongRuoyu/shortener.git",
      tag:      "v0.2.2",
      revision: "c9e70f4042941a66c52c836bdebc17931d500116"
  license "MIT"
  head "https://github.com/ZhongRuoyu/shortener.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/zhongruoyu/zhongruoyu-homebrew-tap"
    manifest_sha256 "a89f4d67993576ee3685c5ed5f3d788a4b4010539216e606943278409e354f8f"
    sha256 cellar: :any_skip_relocation, arm64_golden_gate: "2049b2482f2bf3dfb0b59c41c07ddcc5467af57b20a8d40f19b099775f0f3130"
    sha256 cellar: :any_skip_relocation, arm64_tahoe:       "0913beff7ae8fa10a3e575e8294def33c97f595d6f4be6bcd690bbfa1d1543ce"
    sha256 cellar: :any_skip_relocation, arm64_sequoia:     "f31b3c8df3c4868c3ce71ff520e8d81d12c52d3a49d4b62e964065130222b0c6"
    sha256 cellar: :any,                 arm64_linux:       "920470a28e92b47720b50df9559dd512fad2f0234d2cbd206a91e9e6f5f13895"
    sha256 cellar: :any,                 x86_64_linux:      "92c191f0eace9d06437f7481974b3356d1daca70572a478d7426f8552c292e96"
  end

  depends_on "rust" => :build
  uses_from_macos "sqlite"

  def install
    system "cargo", "install", *std_cargo_args
    bin.children.each do |binary|
      generate_completions_from_executable(binary, "completions")
    end
  end

  test do
    require "utils/linkage"

    assert_match version.to_s, shell_output("#{bin}/shortener --version")

    system "sqlite3", "shortener.db", "VACUUM;"

    system bin/"shortener-key", "-d", "shortener.db", "create-user", "test"
    key = shell_output("#{bin}/shortener-key -d shortener.db create-key test").chomp

    begin
      port = free_port
      shorten_args = %W[
        --auth
        --database shortener.db
        --listen-port #{port}
      ]
      pid = spawn bin/"shortener", *shorten_args

      sleep 1

      code = "brew"
      page = "https://brew.sh/"
      curl_args = [
        "-H", "Authorization: Bearer #{key}",
        "http://localhost:#{port}/#{code}",
        "-d", page
      ]
      system "curl", *curl_args
      assert_equal page, shell_output("curl http://localhost:#{port}/#{code}").chomp
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end

    assert_equal page, shell_output("#{bin}/shortener-url -d shortener.db get #{code}").chomp

    dylibs = []
    dylibs << (formula_opt_lib("sqlite")/shared_library("libsqlite3")) if OS.linux?
    dylibs.each do |library|
      bin.children.each do |binary|
        assert Utils.binary_linked_to_library?(binary, library),
              "No linkage with #{library.basename}! Cargo is likely using a vendored version."
      end
    end
  end
end
