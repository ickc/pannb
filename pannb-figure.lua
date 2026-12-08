--[[
pannb-figure.lua: figures from a notebook's outputs, as a pandoc Lua filter.

    ![The fit, and its bands](#fig-bands){include="analysis.ipynb"}

    ::: {include="analysis.ipynb"}
    ![The fit, and its bands](#fig-bands)

    ![The same as a bitmap](#fig-bands){type="image/png"}
    :::

It runs after panclude (https://github.com/ickc/panclude), which reads the
notebook: the div then holds the notebook's cells after its own blocks.
This filter gives each image of the div's own blocks whose target is
"#LABEL" the image of that cell's output, and drops the cells. A cell is
named by its identifier, by a "#| label: LABEL" line of its code, or by a
tag. Of an output's formats it takes the one named by type="MIME/TYPE",
else the best for the format being written.

It reads no file, runs no program and calls no reader: it only rearranges
what the document already holds.

License: BSD-3-Clause
]]

PANDOC_VERSION:must_be_at_least '3.1.1'

-- The extensions pandoc's notebook reader gives the media of each type.
local EXTENSIONS = {
  ['image/svg+xml'] = { 'svg' },
  ['image/png'] = { 'png' },
  ['image/jpeg'] = { 'jpg', 'jpeg' },
  ['image/gif'] = { 'gif' },
  ['application/pdf'] = { 'pdf' },
}

-- The order of preference when the image names no type, by the format
-- being written: nbconvert's display priorities for HTML and LaTeX, and
-- bitmaps first for the office formats, which cannot show the others
-- without a converter.
local PREFERENCE = {
  latex = { 'pdf', 'png', 'jpg', 'jpeg', 'gif', 'svg' },
  office = { 'png', 'jpg', 'jpeg', 'gif', 'svg', 'pdf' },
  other = { 'svg', 'png', 'jpg', 'jpeg', 'gif', 'pdf' },
}

local function preference()
  if FORMAT == 'latex' or FORMAT == 'beamer' or FORMAT == 'context' then
    return PREFERENCE.latex
  elseif FORMAT == 'docx' or FORMAT == 'odt' or FORMAT == 'pptx' or FORMAT == 'rtf' then
    return PREFERENCE.office
  end
  return PREFERENCE.other
end

-- (pandoc.log came with pandoc 3.2)
local function warn(message)
  message = 'pannb-figure: ' .. message
  if pandoc.log then
    pandoc.log.warn(message)
  else
    io.stderr:write('[WARNING] ' .. message .. '\n')
  end
end

local function extension(src)
  return (src:match('%.([^./]+)$') or ''):lower()
end

local function is_cell(block)
  return block.t == 'Div' and block.classes:includes('cell')
end

-- The names of a cell, in the order they are tried: its identifier, the
-- label its code gives as a cell option (the language's comment sign,
-- then "|"), and its tags (the reader keeps them as JSON).
local function names(cell)
  local label
  local code = cell.content[1]
  if code and code.t == 'CodeBlock' then
    for line in code.text:gmatch('[^\n]+') do
      local option = line:match('^%s*%p+|%s*(.*)$')
      if not option then break end
      label = label or option:match('^label:%s*["\']?([^"\'%s]+)')
    end
  end
  local tags = {}
  local written = cell.attributes.tags
  if written then
    local ok, list = pcall(pandoc.json.decode, written, false)
    if ok and type(list) == 'table' then
      for _, tag in ipairs(list) do tags[tostring(tag)] = true end
    end
  end
  return { identifier = cell.identifier, label = label, tags = tags }
end

local function find_cell(cells, label)
  for _, by in ipairs({ 'identifier', 'label' }) do
    for _, cell in ipairs(cells) do
      if cell.names[by] == label then return cell end
    end
  end
  for _, cell in ipairs(cells) do
    if cell.names.tags[label] then return cell end
  end
end

-- The images of a cell's first output that has any: one for each format
-- of the output.
local function output_images(cell)
  for _, block in ipairs(cell.div.content) do
    if block.t == 'Div' and block.classes:includes('output') then
      local images = {}
      for _, inner in ipairs(block.content) do
        if (inner.t == 'Para' or inner.t == 'Plain') and #inner.content == 1
            and inner.content[1].t == 'Image' then
          images[#images + 1] = inner.content[1]
        end
      end
      if #images > 0 then return images end
    end
  end
  return {}
end

local function choose(images, wanted)
  for _, ext in ipairs(wanted) do
    for _, image in ipairs(images) do
      if extension(image.src) == ext then return image end
    end
  end
end

-- The image an "#LABEL" image stands for; nil, with a warning, when
-- there is none.
local function resolve(image, label, cells)
  local cell = find_cell(cells, label)
  if not cell then
    -- pandoc's reader adds --default-image-extension to a target that
    -- has no extension, a fragment's too: "#fig-bands" comes as
    -- "#fig-bands.png" where one is set (Quarto sets one)
    local bare = label:match('^(.+)%.[^./]+$')
    cell = bare and find_cell(cells, bare)
    if cell then label = bare end
  end
  if not cell then
    warn(('no cell is named "%s"'):format(label))
    return nil
  end
  local images = output_images(cell)
  if #images == 0 then
    warn(('the cell "%s" has no output with an image'):format(label))
    return nil
  end
  local type_ = image.attributes.type
  if type_ then
    local found = EXTENSIONS[type_] and choose(images, EXTENSIONS[type_])
    if not found then
      warn(('the cell "%s" has no output of type "%s"'):format(label, type_))
    end
    return found
  end
  -- a format this filter does not rank is still an image: the first
  return choose(images, preference()) or images[1]
end

function Div(div)
  local own, cells = pandoc.Blocks({}), {}
  for _, block in ipairs(div.content) do
    if is_cell(block) then
      cells[#cells + 1] = { div = block, names = names(block) }
    else
      own:insert(block)
    end
  end
  if #cells == 0 then return nil end

  -- Only a div that asks for a figure is this filter's: a notebook
  -- included whole is left as it is.
  local asked = false
  own = own:walk({
    Image = function(image)
      local label = image.src:match('^#(.+)$')
      if not label then return nil end
      asked = true
      local found = resolve(image, label, cells)
      if not found then return nil end
      image.src = found.src
      image.attributes.type = nil
      -- the size the notebook records for the output, unless one is
      -- given here
      if not image.attributes.width and not image.attributes.height then
        image.attributes.width = found.attributes.width
        image.attributes.height = found.attributes.height
      end
      return image
    end,
  })
  if not asked then return nil end

  -- The div panclude made around an image has nothing of its own: only
  -- its blocks stay. A div the author wrote stays, without the cells.
  if div.identifier == '' and #div.classes == 0 and #div.attributes == 0 then
    return own
  end
  div.content = own
  return div
end
