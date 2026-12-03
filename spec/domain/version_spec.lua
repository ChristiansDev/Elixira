local loader = require("spec.support.loader")

describe("Version", function()
  local Version

  before_each(function()
    Version = loader.loadFiles({ "Domain/Version.lua" }).Version
  end)

  it("CA19.1: acepta X.Y.Z y vX.Y.Z", function()
    assert.are.same({ major = 0, minor = 2, patch = 3 }, Version.parse("v0.2.3"))
    assert.are.same({ major = 10, minor = 0, patch = 999 }, Version.parse("10.0.999"))
  end)

  it("CA19.1: rechaza cualquier otro texto", function()
    local invalid = {
      "", "@project-version@", "v0.2.3-4-gabc1234", "1.2", "1.2.3.4", "1.2.3 ", "-1.2.3",
      "1.2.a", "1000.0.0", "v1.2.3\n", string.rep("1", 40),
    }
    for _, text in ipairs(invalid) do
      assert.is_nil(Version.parse(text), text)
    end
    assert.is_nil(Version.parse(nil))
    assert.is_nil(Version.parse(12))
  end)

  it("CA19.2: compara mayor, menor y parche en orden", function()
    local parse = Version.parse
    assert.are.equal(-1, Version.compare(parse("0.2.3"), parse("0.10.0")))
    assert.are.equal(1, Version.compare(parse("1.0.0"), parse("0.99.99")))
    assert.are.equal(0, Version.compare(parse("v1.2.3"), parse("1.2.3")))
    assert.are.equal(-1, Version.compare(parse("1.2.3"), parse("1.2.4")))
    assert.are.equal("0.2.3", Version.format(parse("v0.2.3")))
  end)

  it("CA19.3: codifica y decodifica solo VER:X.Y.Z", function()
    assert.are.equal("VER:0.2.3", Version.encode(Version.parse("0.2.3")))
    assert.are.same({ major = 0, minor = 3, patch = 0 }, Version.decode("VER:0.3.0"))
    local invalid = { "0.3.0", "VER:", "VER:abc", "ver:0.3.0", "VER:0.3.0;x", "VER:" .. string.rep("9", 40) }
    for _, message in ipairs(invalid) do
      assert.is_nil(Version.decode(message), message)
    end
    assert.is_nil(Version.decode({}))
  end)

  describe("newChecker", function()
    local checker

    before_each(function()
      checker = Version.newChecker(Version.parse("0.2.3"))
    end)

    it("CA19.4: avisa una sola vez por sesión de una versión mayor y verosímil", function()
      assert.are.same({ notify = "0.3.0" }, checker.receive("VER:0.3.0"))
      assert.are.same({}, checker.receive("VER:0.4.0"))
      assert.are.equal("0.4.0", checker.latest())
    end)

    it("CA19.4: marca para responder a una versión menor", function()
      assert.are.same({ reply = true }, checker.receive("VER:0.2.2"))
    end)

    it("CA19.4: ignora versiones iguales, inválidas o con un salto de mayor de más de una unidad", function()
      for _, message in ipairs({ "VER:0.2.3", "basura", "VER:2.0.0", "VER:999.0.0" }) do
        assert.are.same({}, checker.receive(message), message)
      end
      assert.is_nil(checker.latest())
      assert.are.same({ notify = "1.0.0" }, checker.receive("VER:1.0.0"))
    end)

    it("CA19.5: avisa al entrar de una versión guardada en otra sesión y no repite", function()
      checker = Version.newChecker(Version.parse("0.2.3"), "0.3.0")
      assert.are.equal("0.3.0", checker.pending())
      assert.is_nil(checker.pending())
      assert.are.same({}, checker.receive("VER:0.3.1"))
    end)

    it("CA19.5 y CA19.13: olvida la versión guardada si la instalada ya la alcanza", function()
      checker = Version.newChecker(Version.parse("0.3.0"), "0.3.0")
      assert.is_nil(checker.pending())
      assert.is_nil(checker.latest())
    end)

    it("CA19.5: ignora una versión guardada inverosímil", function()
      checker = Version.newChecker(Version.parse("0.2.3"), "7.0.0")
      assert.is_nil(checker.pending())
      assert.is_nil(checker.latest())
    end)
  end)
end)
