local _,ns=...
-- P6.4 Catalog search for the recording and export trees. Local, no network. Finds types and
-- categories by name, English name, description, keywords and type key; case-insensitive, umlauts
-- folded, partial words, several words (all must match), related terms (Catalog.concepts) and small
-- typos. The search only filters the view; it never changes a selection.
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

-- Does query word q match haystack word w? Exact, prefix, part of the word, or a small typo.
local function wordMatch(q,w)
    if w==q then return 3 end
    if #q>=2 and w:sub(1,#q)==q then return 2 end
    if #q>=3 and w:find(q,1,true) then return 2 end
    -- two typos from six letters on: swapped letters ("Psoiton") count as one (ingame test 11.12.2026)
    local allowed=#q>=6 and 2 or (#q>=4 and 1 or 0)
    if allowed>0 and distance(q,w,allowed)<=allowed then return 1 end
    return 0
end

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

-- Terms for one query word: the word itself plus all words of related-term groups it matches.
local function expand(q)
    local out={{q,1}}
    for _,group in ipairs(index.concepts) do
        for _,w in ipairs(group) do
            -- related terms only through a close word: one typo at most ("kosten" must not reach "looten")
            if wordMatch(q,w)>=2 or (#q>=4 and distance(q,w,1)<=1) then
                for _,x in ipairs(group) do if x~=q then out[#out+1]={x,0.6} end end
                break
            end
        end
    end
    return out
end

local function score(entry,terms)
    local best=0
    for _,term in ipairs(terms) do
        local q,weight=term[1],term[2]
        for field,factor in pairs({name=3,tags=2,desc=1}) do
            for _,w in ipairs(entry[field] or {}) do
                local m=wordMatch(q,w)
                if m>0 then
                    -- related terms only count as whole words or prefixes, not as fragments
                    if weight==1 or m>=2 and w:sub(1,#q)==q or m==3 then
                        local s=m*factor*weight
                        if s>best then best=s end
                    end
                end
            end
        end
    end
    return best
end

-- Returns {types={kind=score}, categories={id=score}, visible={id=true}} where visible contains every
-- matching category and the ancestors of every hit. Empty query returns nil (show the full tree).
function Q.match(query)
    local qs=words(query)
    if #qs==0 then return nil end
    if not index then build() end
    local expanded={}
    for i,q in ipairs(qs) do expanded[i]=expand(q) end
    local result={types={},categories={},visible={}}
    local function all(entry,extra)
        local total=0
        for _,terms in ipairs(expanded) do
            local s=score(entry,terms)
            if s==0 and extra then s=score(extra,terms)*0.5 end
            if s==0 then return 0 end
            total=total+s
        end
        return total
    end
    -- Weak side hits (a related term in a description, a typo) are dropped when much better hits
    -- exist: only hits of at least RELEVANCE of the best score stay.
    local types,cats,best={},{},0
    for kind,entry in pairs(index.types) do
        local s=all(entry,index.categories[K.types[kind].category])
        if s>0 then types[kind]=s; if s>best then best=s end end
    end
    for id,entry in pairs(index.categories) do
        local s=all(entry)
        if s>0 then cats[id]=s; if s>best then best=s end end
    end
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
    return result
end
