# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe PackageMetrics::Report::Html::Escaping do
  describe ".escape" do
    it "escapes the five HTML-special characters" do
      expect(described_class.escape(%(&<>"'))).to eq("&amp;&lt;&gt;&quot;&#39;")
    end

    it "turns nil into an empty string" do
      expect(described_class.escape(nil)).to eq("")
    end

    it "stringifies non-string values" do
      expect(described_class.escape(12)).to eq("12")
    end

    it "leaves plain text untouched" do
      expect(described_class.escape("SimpleApp::Billing")).to eq("SimpleApp::Billing")
    end
  end

  describe ".json_script" do
    subject(:embedded) { described_class.json_script(payload) }

    let(:payload) do
      {
        "name" => %(</script><script>alert("x")</script>),
        "path" => "a&b",
        "line_separator" => "before\u2028after",
        "paragraph_separator" => "before\u2029after"
      }
    end

    it "writes the explicit JSON escapes" do
      expect(embedded).to include("\\u003c/script\\u003e")
      expect(embedded).to include("\\u0026")
      expect(embedded).to include("\\u2028")
      expect(embedded).to include("\\u2029")
    end

    it "never emits a raw script terminator" do
      expect(embedded).not_to include("</script>")
    end

    it "preserves the decoded payload" do
      expect(JSON.parse(embedded)).to eq(payload)
    end

    it "produces deterministic output" do
      first = described_class.json_script(payload)
      second = described_class.json_script(payload)

      expect(first).to eq(second)
    end
  end
end
