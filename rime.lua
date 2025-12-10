--[[
	Rime Lua 配置文件
	作者: 空山明月、shawx
	修改日期: 2025-12-10
	更新: 优化代码结构，模块化整理，移除冗余功能
]]

-- =================================================================
-- == 外部依赖引入 ==
-- =================================================================

-- 拆分数据匹配
new_spelling = require("new_spelling")

-- 监控并记录自造词至文件等，必须配置lua_processor@submit_text_processor
submit_text_processor = require("Submit_text")
helper = require("helper")
switch_processor = require("switcher")
calculator = require("calculator")

-- 日期时间相关模块
require("lunarDate")
require("lunarJq")
require("lunarGz")
require("number")

-- =================================================================
-- == 全局配置变量 ==
-- =================================================================

-- 关键字配置
rv_var = {
	week_var = "week",
	date_var = "date", 
	nl_var = "nl",
	time_var = "time",
	jq_var = "jq",
	switch_keyword = "next",
	help = "help",
	switch_schema = "mode"
}

-- 开关参数配置
trad_keyword = "zh_trad"		-- 简繁切换switcher参数
single_keyword = "single_char"	-- 单字过滤switcher参数
spelling_keyword = "new_spelling"	-- 拆分switcher参数
GB2312_keyword = "GB2312"		-- GB2312开关switcher参数
emoji_keyword = "show_es"		-- emoji开关switcher参数

-- 活动开关项关键字
candidate_keywords = {
	{"Emoji😀", "Emoji😀", emoji_keyword},
	{"简繁", "簡繁", trad_keyword},
	{"拆分", "拆分", spelling_keyword},
	{"GB2312过滤", "GB2312過濾", GB2312_keyword},
	{"单字模式", "單字模式", single_keyword}
}

-- 日期时间快捷输入映射
str_date_time = {
	today = "wygd",
	next_day = "jegd", 
	after_next_day = "rggd",
	lastday = "jtgd",
	before_lastday = "uegd",
	time = "jfuj",
	this_week = "sgmf",
	last_week = "hhmf",
	next_week = "ghmf",
	this_month = "sgee",
	last_month = "hhee",
	next_month = "ghee"
}

-- =================================================================
-- == Rime环境相关函数 ==
-- =================================================================

-- 获取Rime所有目录信息
function GetRimeAllDir()
	local sync_dir = rime_api.get_sync_dir()					-- 获取同步资料目录
	-- local rime_version = rime_api.get_rime_version()		-- 获取rime版本号macos无效
	local shared_data_dir = rime_api.get_shared_data_dir()		-- 获取程序目录data路径
	local user_data_dir = rime_api.get_user_data_dir()			-- 获取用户目录路径
	
	return {
		sync_dir = sync_dir or "",
		rime_version = rime_version or "",
		shared_data_dir = shared_data_dir or "",
		user_data_dir = user_data_dir or ""
	}
end

-- 获取方案名称
local function get_schema_name(schema_id)
	local user_data_dir = rime_api.get_user_data_dir()
	local schema_name = ""
	
	if user_data_dir:find("/") then 
		user_data_dir = user_data_dir.."/"..schema_id..".schema.yaml" 
	else 
		user_data_dir = user_data_dir.."\\"..schema_id..".schema.yaml" 
	end
	
	local file = io.open(user_data_dir, "rb")
	if file then
		for line in file:lines() do
			local m, n = line:match("(%s*name%:%s)%s*%p*([^%c%s]+)%p*")
			if m and n then
				return n:gsub("[']+$", ""):gsub('["]+$', '')
			end
		end
		file:close()
		return schema_name
	end
	return schema_name
end

-- 获取方案列表
local function get_schema_list()
	local user_data_dir = rime_api.get_user_data_dir()
	if user_data_dir:find("/") then 
		user_data_dir = user_data_dir.."/build/default.yaml" 
	else 
		user_data_dir = user_data_dir.."\\build\\default.yaml" 
	end
	
	local file = io.open(user_data_dir, "rb")
	if file then
		local schema_list = {}
		for line in file:lines() do
			local m, n = line:match("(%-%s*schema%:%s)([^%c%s]+)")
			if m and n then
				local name = get_schema_name(n)
				if name ~= "" then 
					table.insert(schema_list, {n, name}) 
				end
			end
		end
		file:close()
		return schema_list
	end
end

-- 初始化路径和方案信息
local rime_dirs = GetRimeAllDir()
local RimeDefaultDir = ""
local enable_schema_list = get_schema_list()
local debug_path = debug.getinfo(1, "S").source:sub(2):sub(1, -10)

if rime_dirs.shared_data_dir == debug_path then
	RimeDefaultDir = rime_dirs.shared_data_dir
elseif rime_dirs.user_data_dir == debug_path then
	RimeDefaultDir = rime_dirs.user_data_dir
else
	RimeDefaultDir = debug_path
end

-- 自造词文件存放路径
local userphrasepath = ""
if RimeDefaultDir ~= "" then
	if RimeDefaultDir:find("\\") then
		userphrasepath = RimeDefaultDir.."\\user_manual_phrase.txt"
	elseif RimeDefaultDir:find("/") then
		userphrasepath = RimeDefaultDir.."/user_manual_phrase.txt"
	end
end

-- =================================================================
-- == 工具函数库 ==
-- =================================================================

-- 查看某值是否为表tbl中的value值
function table.vIn(tbl, value)
	if tbl == nil then
		return false
	end
	for k, v in pairs(tbl) do
		if v == value then
			return true
		end
	end
	return false
end

-- 格式化Rime目录路径
function formatRimeDir(FilePath, dirName)
	FilePath = FilePath or debug.getinfo(1, "S").source:sub(2):sub(1, -10)
	
	if FilePath:find("\\") then
		if dirName:find("/") then dirName = dirName:gsub("/", "\\") end
		return FilePath .."\\" .. dirName .. "\\"
	elseif FilePath:find("/") then
		if dirName:find("\\") then dirName = dirName:gsub("\\", "/") end
		return FilePath .. "/" ..dirName .. "/"
	else
		if dirName:find("/") then dirName = dirName:gsub("/", "\\") end
		return FilePath .. "\\" .. dirName .. "\\"
	end
end

-- 执行命令并返回结果
function RunScript(cmd, raw) 
	local f = assert(io.popen(cmd, 'r')) 
	local s = assert(f:read('*a')) 
	f:close() 
	
	if raw then return s end 
	s = string.gsub(s, '^%s+', '') 
	s = string.gsub(s, '%s+$', '') 
	s = string.gsub(s, '[\n\r]+', ' ') 
	return s 
end

-- 捕获并执行文件
function RunCapture(filepath)
	local file = io.open(filepath, "r")
	if file ~= nil then
		io.popen(filepath)
		file:close(file)
		return 1
	end
	return 0
end

-- =================================================================
-- == 日期时间处理模块 ==
-- =================================================================

-- 分割字符串工具
local function split(str, reps)
	local resultStrList = {}
	string.gsub(str, '[^'..reps..']+', function(w)
		table.insert(resultStrList, w)
	end)
	return resultStrList
end

-- 年天数判断
local function IsLeap(y)
	local year = tonumber(y)
	if math.fmod(year, 400) ~= 0 and math.fmod(year, 4) == 0 or math.fmod(year, 400) == 0 then 
		return 366
	else 
		return 365 
	end
end

-- 格式化时间（上午/下午）
local function format_Time()
	if os.date("%p") == "AM" then 
		return "上午" 
	else 
		return "下午" 
	end
end

-- 星期格式转换
local function format_week(n)
	local obj = {"日", "一", "二", "三", "四", "五", "六"}
	if tonumber(n) == 1 then 
		return "周"..obj[os.date("%w")+1] 
	elseif tonumber(n) == 2 then 
		return "星期"..obj[os.date("%w")+1] 
	else
		return "礼拜"..obj[os.date("%w")+1] 
	end
end

-- 将数字转换成中文数字
local function num2strcn(strNum)
	local hzNum = {"一", "二", "三", "四", "五", "六", "七", "八", "九", "零"}
	local hzWei = {"十", "百", "千"}
	local strValue = ""

	local num = tonumber(strNum)
	if num < 10 then
		if num == 0 then
			num = 10
		end
		strValue = hzNum[num]
	end

	if num >= 10 and num < 20 then
		if num == 10 then
			strValue = hzWei[1]
		else
			local sencValue = string.sub(strNum, 2, 2)
			strValue = hzWei[1]..hzNum[tonumber(sencValue)]
		end
	end

	if num >= 20 and num < 100 then
		local firstValue = string.sub(strNum, 1, 1)
		local sencValue = string.sub(strNum, 2, 2)

		if sencValue == "0" then
			strValue = hzNum[tonumber(firstValue)]..hzWei[1]
		else
			strValue = hzNum[tonumber(firstValue)]..hzWei[1]..hzNum[tonumber(sencValue)]
		end
	end

	return strValue
end

-- 将时间字符串转换成中文时间格式
local function date2strcn(strDate)
	local hzNum = {"一", "二", "三", "四", "五", "六", "七", "八", "九", "零"}
	local strYear = ""
	local strMoth = ""
	local strDay = ""

	local dtArray = split(strDate, '.')
	for i = 1, #dtArray do
		local szNum = dtArray[i]

		for j = 1, string.len(tostring(szNum)) do
			local strNum = string.sub(szNum, j, j)

			if i == 1 then
				if strNum == "0" then
					strNum = "10"
				end
				local index = tonumber(strNum)
				local strValue = hzNum[index]
				strYear = strYear..strValue
			end

			if i == 2 then
				if j == 1 then
					if strNum ~= "0" then
						local index = tonumber(strNum)
						local strValue = hzNum[index]
						strMoth = strMoth..strValue.."十"
					end
				end

				if j == 2 then
					if strNum ~= "0" then
						local index = tonumber(strNum)
						local strValue = hzNum[index]
						strMoth = strMoth..strValue
					end
				end
			end

			if i == 3 then
				if j == 1 then
					if strNum ~= "0" then
						local index = tonumber(strNum)
						local strValue = hzNum[index]

						if strNum == "1" then
							strDay = strDay.."十"
						else
							strDay = strDay..strValue.."十"
						end
					end
				end

				if j == 2 then
					if strNum ~= "0" then
						local index = tonumber(strNum)
						local strValue = hzNum[index]
						strDay = strDay..strValue
					end
				end
			end
		end
	end
    
    return strYear.."年"..strMoth.."月"..strDay.."日"
end

-- 时间向前或向后计算
local function addDaysToDate(days, format)
    return os.date(format, os.time() + days * 86400)
end

-- 获取本月相邻月份同一天时的日期
local function get_month_sameday(is_next)
	local offset_days = 0
	local this_year, this_month = os.date("%Y", os.time()), os.date("%m", os.time())
	local now_days = os.date("%d", os.time())  -- 本月第几天
	
	local last_month, next_month = 0, 0
	local this_day_amount = 0
	local last_day_amount = 0
	local next_day_amount = 0

	if is_next then
		-- 如果现在是12月份，需要向后推一年
		if this_month == 12 then
			last_month, next_month = this_month - 1, 1
		else
			last_month, next_month = this_month - 1, this_month + 1
		end

		this_day_amount = os.date("%d", os.time({year = this_year, month = this_month+1, day = 0}))
		next_day_amount = os.date("%d", os.time({year = this_year, month = next_month+1, day = 0}))	

		-- 如果时间间隔超出了下个月的最后一天，则按最后一天算
		local temp_offset_max = this_day_amount
		local temp_offset_min = this_day_amount - now_days + next_day_amount
		if now_days >= next_day_amount then
			offset_days = temp_offset_min
		else
			offset_days = temp_offset_max
		end
	else
		-- 如果当前是1月份，需要向前推一年
		if this_month == 1 then
			last_month, next_month = 12, this_month + 1
		else
			last_month, next_month = this_month - 1, this_month + 1
		end

		this_day_amount = os.date("%d", os.time({year = this_year, month = this_month+1, day = 0}))
		last_day_amount = os.date("%d", os.time({year = this_year, month = last_month+1, day = 0}))	

		-- 如果时间间隔超出了下个月的最后一天，则按最后一天算
		if now_days <= last_day_amount then
			offset_days = last_day_amount
		else
			offset_days = now_days
		end
	end
    
	return offset_days
end

-- =================================================================
-- == 农历和节气模块 ==
-- =================================================================

-- 获取农历时辰
local GetLunarSichen = function(time, t)
	local time = tonumber(time)
	local LunarSichen = {
		"子时(夜半｜三更)", "丑时(鸡鸣｜四更)", "寅时(平旦｜五更)", "卯时(日出)", 
		"辰时(食时)", "巳时(隅中)", "午时(日中)", "未时(日昳)", 
		"申时(哺时)", "酉时(日入)", "戌时(黄昏｜一更)", "亥时(人定｜二更)"
	}
	
	if tonumber(t) == 1 then 
		sj = math.floor((time+1)/2)+1 
	elseif tonumber(t) == 0 then 
		sj = math.floor((time+13)/2)+1 
	end
	
	if sj > 12 then 
		return LunarSichen[sj-12] 
	else 
		return LunarSichen[sj] 
	end
end

-- 中文日期转换
function CnDate_translator(y)
	local t, cstr, t2, t1
	cstr = {"〇","一","二","三","四","五","六","七","八","九"}
	t = ""
	t1 = tostring(y)
	
	if t1.len(tostring(t1)) ~= 8 then return t1 end
	
	for i = 1, t1.len(t1) do
		t2 = cstr[tonumber(t1.sub(t1, i, i))+1]
		if i == 5 and t2 ~= "〇" then 
			t2 = "年十" 
		elseif i == 5 and t2 == "〇" then 
			t2 = "年"  
		end
		if i == 6 and t2 ~= "〇" then 
			t2 = t2 .. "月" 
		elseif i == 6 and t2 == "〇" then 
			t2 = "月"  
		end
		if i == 7 and tonumber(t1.sub(t1, 7, 7)) > 1 then 
			t2 = t2 .. "十" 
		elseif i == 7 and t2 == "〇" then 
			t2 = "" 
		elseif i == 7 and tonumber(t1.sub(t1, 7, 7)) == 1 then 
			t2 = "十" 
		end
		if i == 8 and t2 ~= "〇" then 
			t2 = t2 .. "日" 
		elseif i == 8 and t2 == "〇" then 
			t2 = "日"  
		end
		t = t .. t2
	end
	return t
end

-- 查询农历信息
local function QueryLunarInfo(date)
	local str, LunarDate, LunarGz, result, DateTime
	date = tostring(date) 
	result = {}
	
	str = date:gsub("^(%u+)", "")
	if string.match(str, "^(20)%d%d+$") ~= nil or string.match(str, "^(19)%d%d+$") ~= nil then
		if string.len(str) == 4 then 
			str = str..string.sub(os.date("%m%d%H"), 1) 
		elseif string.len(str) == 5 then 
			str = str..string.sub(os.date("%m%d%H"), 2) 
		elseif string.len(str) == 6 then 
			str = str..string.sub(os.date("%m%d%H"), 3) 
		elseif string.len(str) == 7 then 
			str = str..string.sub(os.date("%m%d%H"), 4)
		elseif string.len(str) == 8 then 
			str = str..string.sub(os.date("%m%d%H"), 5) 
		elseif string.len(str) == 9 then 
			str = str..string.sub(os.date("%m%d%H"), 6) 
		else 
			str = string.sub(str, 1, 10) 
		end
		
		if tonumber(string.sub(str, 5, 6)) > 12 or tonumber(string.sub(str, 5, 6)) < 1 or tonumber(string.sub(str, 7, 8)) > 31 or tonumber(string.sub(str, 7, 8)) < 1 or tonumber(string.sub(str, 9, 10)) > 24 then 
			return result 
		end
		
		LunarDate = Date2LunarDate(str)
		LunarGz = lunarJzl(str)
		DateTime = LunarDate2Date(str, 0)
		
		if LunarGz ~= nil then
			result = {
				{CnDate_translator(string.sub(str, 1, 8)), "〈中文日期〉"},
				{LunarDate, "〈公历⇉农历〉"},
				{LunarGz, "〈公历⇉干支〉"}
			}
			
			if tonumber(string.sub(str, 7, 8)) < 31 then
				table.insert(result, {DateTime, "〈农历⇉公历〉"})
				local leapDate = {LunarDate2Date(str, 1).."（闰）", "〈农历⇉公历〉"}
				if string.match(leapDate[1], "^(%d+)") ~= nil then 
					table.insert(result, leapDate) 
				end
			end
		end
	end

	return result
end

-- =================================================================
-- == 翻译器函数 ==
-- =================================================================

-- 从当前日期向前或向后计算
function somedate_translator(input, seg, days)
	local keyword = rv_var["date_var"]
	if (input == keyword) then
		local dates = {
			addDaysToDate(days, "%Y年%m月%d日"),
			addDaysToDate(days, "%Y-%m-%d"),
			addDaysToDate(days, "%Y%m%d"),
			date2strcn(addDaysToDate(days, "%Y.%m.%d"))
		}
		
		for i = 1, #dates do
			yield(Candidate(keyword, seg.start, seg._end, dates[i], "〈日期〉"))
		end
		dates = nil
	end
end

-- 公历日期翻译器
function date_translator(input, seg)
	local keyword = rv_var["date_var"]
	if (input == keyword) then
		local dates = {
			os.date("%Y年%m月%d日"),
			os.date("%Y-%m-%d"),
			os.date("%Y%m%d"),
			date2strcn(os.date("%Y.%m.%d"))
		}
		
		for i = 1, #dates do
			yield(Candidate(keyword, seg.start, seg._end, dates[i], "〈日期〉"))
		end
		dates = nil
	end
end

-- 公历时间翻译器
function time_translator(input, seg)
	local keyword = rv_var["time_var"]
	if (input == keyword) then
		local times = {
			os.date("%H:%M:%S"),
			os.date("%H").."时"..os.date("%M").."分"..os.date("%S").."秒",
			num2strcn(tostring(os.date("%H"))).."时"..num2strcn(tostring(os.date("%M"))).."分"..num2strcn(tostring(os.date("%S"))).."秒"
		}
		
		for i = 1, #times do
			yield(Candidate(keyword, seg.start, seg._end, times[i], "〈时间〉"))
		end
		times = nil
	end
end

-- 农历日期翻译器
function lunar_translator(input, seg)
	local keyword = rv_var["nl_var"]
	if (input == keyword) then
		local lunar = {
			{Date2LunarDate(os.date("%Y%m%d")) .. JQtest(os.date("%Y%m%d")), "〈公历⇉农历〉"},
			{Date2LunarDate(os.date("%Y%m%d")) .. GetLunarSichen(os.date("%H"), 1), "〈公历⇉农历〉"},
			{lunarJzl(os.date("%Y%m%d%H")), "〈公历⇉干支〉"},
			{LunarDate2Date(os.date("%Y%m%d"), 0), "〈农历⇉公历〉"}
		}
		
		local leapDate = {LunarDate2Date(os.date("%Y%m%d"), 1).."（闰）", "〈农历⇉公历〉"}
		if string.match(leapDate[1], "^(%d+)") ~= nil then 
			table.insert(lunar, leapDate) 
		end
		
		for i = 1, #lunar do
			yield(Candidate(keyword, seg.start, seg._end, lunar[i][1], lunar[i][2]))
		end
		lunar = nil
	end
end

-- 农历查询翻译器
function QueryLunar_translator(input, seg)
	local str, lunar
	if string.match(input, "^=+(%d+)$") ~= nil then
		str = string.gsub(input, "^(=+)", "")
		if string.match(str, "^(20)%d%d+$") ~= nil or string.match(str, "^(19)%d%d+$") ~= nil then
			lunar = QueryLunarInfo(str)
			if #lunar > 0 then
				for i = 1, #lunar do
					yield(Candidate(input, seg.start, seg._end, lunar[i][1], lunar[i][2]))
				end
			end
		end
	end
end

-- 单字模式过滤器
function single_char(input, env)
	local b = env.engine.context:get_option(single_keyword)
	local input_text = env.engine.context.input
	
	for cand in input:iter() do
		if (not b or utf8.len(cand.text) == 1 or table.vIn(rv_var, input_text) or input_text:find("^z") or input_text:find("^[%u%p]")) then
			yield(cand)
		end
	end
end

-- 星期翻译器
function week_translator(input, seg)
	local keyword = rv_var["week_var"]
	if (input == keyword) then
		local weeks = {
			format_week(1),
			format_week(2),
			format_week(0)
		}
		
		for i = 1, #weeks do
			yield(Candidate(keyword, seg.start, seg._end, weeks[i], "〈星期〉"))
		end
		weeks = nil
	end
end

-- 节气翻译器
function Jq_translator(input, seg)
	local keyword = rv_var["jq_var"]
	if (input == keyword) then
		local jqs = GetNowTimeJq(os.date("%Y%m%d"))
		for i = 1, #jqs do
			yield(Candidate(keyword, seg.start, seg._end, jqs[i], "〈节气〉"))
		end
		jqs = nil
	end
end

-- 数字翻译器
function number_translator(input, seg)
	local str, num, numberPart
	if string.match(input, "^(%u+%d+)(%.?)(%d*)$") ~= nil then
		str = string.gsub(input, "^(%a+)", "")
		numberPart = number_translatorFunc(str)
		
		if #numberPart > 0 then
			for i = 1, #numberPart do
				yield(Candidate(input, seg.start, seg._end, numberPart[i][1], numberPart[i][2]))
			end
		end
	end
end

-- 开关关键词设置
local function set_switch_keywords(input, seg, env)
	local schema = env.engine.schema
	local config = env.engine.schema.config
	local schema_name = env.engine.schema.schema_name or ""
	local schema_id = env.engine.schema.schema_id or ""
	local composition = env.engine.context.composition
	local segment = composition:back()
	local trad_mode = env.engine.context:get_option(trad_keyword)

	if input == rv_var.switch_keyword and #candidate_keywords > 0 or input == rv_var.switch_schema and #enable_schema_list > 0 and trad_mode then
		if schema_name then 
			segment.prompt = " 〈 当前方案："..schema_name.." 〉" 
		end
		
		local cand = nil
		local seg_text = ""
		
		for i = 1, #candidate_keywords do
			if trad_mode then 
				seg_text = candidate_keywords[i][2] 
			else 
				seg_text = candidate_keywords[i][1] 
			end
			
			if env.engine.context:get_option(candidate_keywords[i][3]) then
				cand = Candidate(input, seg.start, seg._end, seg_text, "  ✓")
			else
				cand = Candidate(input, seg.start, seg._end, seg_text, "  ✕")
			end
			
			cand.quality = 100000000
			yield(cand)
		end
		
	elseif input == rv_var.switch_schema and #enable_schema_list > 0 and not trad_mode then
		local select_index = 1
		
		for i = 1, #enable_schema_list do
			if enable_schema_list[i][2] then
				local comment = ""
				if enable_schema_list[i][1] == schema_id then 
					comment = "  ☚"
					select_index = i-1 
				end
				
				local cand = Candidate(input, seg.start, seg._end, enable_schema_list[i][2], comment)
				segment.selected_index = select_index
				cand.quality = 100000000
				yield(cand)
			end
		end
	end
end

-- 时间字符串转译成时间
function str2datetime_translator(input, seg)
	-- 输出今天的日期
	if (input == str_date_time["today"]) then
		date_translator("date", seg)
	end

	-- 输出明天的日期
	if (input == str_date_time["next_day"]) then
		somedate_translator("date", seg, 1)
	end

	-- 输出后天的日期
	if (input == str_date_time["after_next_day"]) then
		somedate_translator("date", seg, 2)
	end

	-- 输出昨天的日期
	if (input == str_date_time["lastday"]) then
		somedate_translator("date", seg, -1)
	end

	-- 输出前天的日期
	if (input == str_date_time["before_lastday"]) then
		somedate_translator("date", seg, -2)
	end

	-- 输出当前时间
	if (input == str_date_time["time"]) then
		time_translator("time", seg)
	end

	-- 输出本周时间：表示本周的当天时间
	if (input == str_date_time["this_week"]) then
		date_translator("date", seg)
	end

	-- 输出上周时间：表示上周对应星期时间
	if (input == str_date_time["last_week"]) then
		somedate_translator("date", seg, -7)
	end

	-- 输出下周时间：表示上周对应星期时间
	if (input == str_date_time["next_week"]) then
		somedate_translator("date", seg, 7)
	end

	-- 输出本月日期，默认是本月当天日期
	if (input == str_date_time["this_month"]) then
		date_translator("date", seg)
	end

	-- 输出上月与当天天数相同的日期，有末则按最后一天计算
	if (input == str_date_time["last_month"]) then
		local days_offset = get_month_sameday(false)
		somedate_translator("date", seg, -days_offset)
	end

	-- 输出下月与当天天数相同的日期，有末则按最后一天计算
	if (input == str_date_time["next_month"]) then
		local days_offset = get_month_sameday(true)
		somedate_translator("date", seg, days_offset)
	end
end

-- =================================================================
-- == 主要入口函数 ==
-- =================================================================

-- 测试和入口函数
function test(input, seg, env)
	-- date_translator(input, seg)
	-- time_translator(input, seg)
	-- week_translator(input, seg)
	lunar_translator(input, seg)
	Jq_translator(input, seg)
	QueryLunar_translator(input, seg)
	-- number_translator(input, seg)
	set_switch_keywords(input, seg, env)
	-- str2datetime_translator(input, seg)
end
