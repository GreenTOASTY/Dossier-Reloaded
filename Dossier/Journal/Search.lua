local _,ns=...
-- P6.4 Catalog search for the recording and export trees. Local, no network. Finds types and
-- categories by name, English name, description, keywords and type key; case-insensitive, umlauts
-- folded, partial words, several words (all must match), related terms (Catalog.concepts) and, only
-- when nothing else matches, small typos. The search only filters the view; it never changes a selection.
local K=ns.Catalog
local Q={RELEVANCE=0.4}
ns.CatalogSearch=Q

local FOLD={["ä"]="ae",["ö"]="oe",["ü"]="ue",["Ä"]="ae",["Ö"]="oe",["Ü"]="ue",["ß"]="ss",["é"]="e",["è"]="e"}
function Q.normalize(text)
    text=tostring(text or "")
    for from,to in pairs(FOLD) do text=text:gsub(from,to) end
    return text:lower()
end
local function words(text)
    local out={}
    for w in Q.normalize(text):gmatch("[%w]+") do out[#out+1]=w end
    return out
end
Q.words=words

-- Damerau-Levenshtein distance, stops early above max.
local function distance(a,b,max)
    local la,lb=#a,#b
    if math.abs(la-lb)>max then return max+1 end
    local prev2,prev,cur={}, {}, {}
    for j=0,lb do prev[j]=j end
    for i=1,la do
        cur={[0]=i}
        local best=i
        for j=1,lb do
            local cost=a:sub(i,i)==b:sub(j,j) and 0 or 1
            local v=math.min(prev[j]+1,cur[j-1]+1,prev[j-1]+cost)
            if i>1 and j>1 and a:sub(i,i)==b:sub(j-1,j-1) and a:sub(i-1,i-1)==b:sub(j,j) then
                v=math.min(v,prev2[j-2]+1)
            end
            cur[j]=v
            if v<best then best=v end
        end
        if best>max then return max+1 end
        prev2,prev=prev,cur
    end
    return prev[lb]
end
Q.distance=distance

-- Simplified 11.12.2026 (ingame: "Reise" found price types through a typo match, typing lagged).
-- Step 1 is strict: whole word, word start, or part of a longer word. Related terms join only
-- through an exact word or word start. Typos are a fallback for queries without any strict hit,
-- keep the first letter and only look at names and keywords. Results are cached per query.
local function strict(q,w)
    if w==q then return 3 end
    if #q>=2 and w:sub(1,#q)==q then return 2 end
    -- part of a compound word ("stufe" in "gegenstandsstufe"), but only behind a real word part:
    -- "reise" must not hit "preise"
    if #q>=4 then
        local at=w:find(q,4,true)
        if at then return 1 end
    end
    return 0
end
local function typo(q,w)
    if #q<4 or w:sub(1,1)~=q:sub(1,1) then return 0 end
    local allowed=#q>=7 and 2 or 1
    -- a typo inside the beginning of a longer word ("Gegenstandstufe" for "gegenstandsstufe…")
    if #w>#q+allowed then w=w:sub(1,#q+1) end
    return distance(q,w,allowed)<=allowed and 1 or 0
end
Q.strict,Q.typo=strict,typo

local index
local function build()
    index={types={},categories={}}
    for kind,t in pairs(K.types) do
        local name=words(t.de.." "..t.en.." "..kind:gsub("%."," "))
        local tags=words(table.concat(t.tags," "))
        local desc=words(t.descDe.." "..t.descEn)
        index.types[kind]={name=name,tags=tags,desc=desc}
    end
    for id,c in pairs(K.categories) do
        index.categories[id]={name=words(c.de.." "..c.en),desc=words(c.descDe.." "..c.descEn)}
    end
    index.concepts={}
    for _,group in ipairs(K.concepts) do
        local g={}
        for _,w in ipairs(group) do for _,x in ipairs(words(w)) do g[#g+1]=x end end
        index.concepts[#index.concepts+1]=g
    end
end

-- Terms for one query word: the word itself plus the words of a related-term group that holds the
-- query word or a word starting with it (from four letters on), or a word the query starts with.
local function expand(q,fuzzy)
    local out={{q,1}}
    if fuzzy then return out end
    for _,group in ipairs(index.concepts) do
        for _,w in ipairs(group) do
            if w==q or (#q>=4 and w:sub(1,#q)==q) or (#w>=4 and q:sub(1,#w)==w) then
                for _,x in ipairs(group) do if x~=q then out[#out+1]={x,0.6} end end
                break
            end
        end
    end
    return out
end

local FIELDS={{"name",3},{"tags",2},{"desc",1}}
local function score(entry,terms,fuzzy)
    local best=0
    for _,term in ipairs(terms) do
        local q,weight=term[1],term[2]
        for _,f in ipairs(FIELDS) do
            local field,factor=f[1],f[2]
            if not (fuzzy and field=="desc") then
                for _,w in ipairs(entry[field] or {}) do
                    local m=fuzzy and typo(q,w) or strict(q,w)
                    -- descriptions and related terms count only as whole words or word starts
                    if m>0 and (m>=2 or (weight==1 and field~="desc")) then
                        local s=m*factor*weight
                        if s>best then best=s end
                    end
                end
            end
        end
    end
    return best
end

local function search(qs,fuzzy)
    local expanded={}
    for i,q in ipairs(qs) do expanded[i]=expand(q,fuzzy) end
    local function all(entry,extra)
        local total=0
        for _,terms in ipairs(expanded) do
            local s=score(entry,terms,fuzzy)
            if s==0 and extra then s=score(extra,terms,fuzzy)*0.5 end
            if s==0 then return 0 end
            total=total+s
        end
        return total
    end
    local types,cats,best={},{},0
    for kind,entry in pairs(index.types) do
        local s=all(entry,index.categories[K.types[kind].category])
        if s>0 then types[kind]=s; if s>best then best=s end end
    end
    for id,entry in pairs(index.categories) do
        local s=all(entry)
        if s>0 then cats[id]=s; if s>best then best=s end end
    end
    return types,cats,best
end

-- Returns {types={kind=score}, categories={id=score}, visible={id=true}} where visible contains every
-- matching category and the ancestors of every hit. Empty query returns nil (show the full tree).
local cache,cached={},0
function Q.match(query)
    local qs=words(query)
    if #qs==0 then return nil end
    if not index then build() end
    local key=table.concat(qs," ")
    if cache[key] then return cache[key] end
    local types,cats,best=search(qs,false)
    if best==0 then types,cats,best=search(qs,true) end
    -- weak side hits are dropped when much better hits exist
    local result={types={},categories={},visible={}}
    local cut=best*Q.RELEVANCE
    for kind,s in pairs(types) do
        if s>=cut then
            result.types[kind]=s
            for _,id in ipairs(K.path(K.types[kind].category)) do result.visible[id]=true end
        end
    end
    for id,s in pairs(cats) do
        if s>=cut then
            result.categories[id]=s
            for _,a in ipairs(K.path(id)) do result.visible[a]=true end
        end
    end
    if cached>=200 then cache,cached={},0 end
    cache[key],cached=result,cached+1
    return result
end
