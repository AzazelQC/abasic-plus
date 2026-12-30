' ABASIC PLUS 64-Bit Transcompiler & Runtime
' Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
'
' This program is free software: you can redistribute it and/or modify
' it under the terms of the GNU General Public License as published by
' the Free Software Foundation, either version 3 of the License, or
' (at your option) any later version.
'
' This program is distributed in the hope that it will be useful,
' but WITHOUT ANY WARRANTY; without even the implied warranty of
' MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
' GNU General Public License for more details.
'
' You should have received a copy of the GNU General Public License
' along with this program.  If not, see <https://gnu.org>.

declare function filter_ti_special_vars(byval s as string) as string
declare function is_prescan_var_list(byval s as string) as boolean
declare function filter_display_accept(byval code_line as string) as string
declare function filter_multi_assign(byval code_line as string) as string
declare function filter_firstpass (byval my_text as string) as string
declare function is_ident_char(byval ch as string) as boolean
declare function is_builtin_str_func(byval fn_name as string) as boolean
declare function filter_variables (byval my_text as string) as string
declare function map_xb_call_name(byval raw_name as string, byval is_sprite_color as boolean) as string
declare function filter_xb_calls(byval code_line as string) as string
declare function is_already_dimmed(byval ident_name as string) as boolean
declare function is_keyword_or_func(byval ident_name as string) as boolean
declare sub collect_double_variables(byval code_line as string)
declare function filter_jumps(byval code_line as string) as string
declare function filter_print(byval code_line as string) as string
declare function filter_reserved_num_vars(byval code_line as string) as string
declare function filter_file_io(byval code_line as string) as string
declare function filter_console_input(byval code_line as string) as string
declare function filter_def_fn(byval code_line as string) as string
declare function strip_inline_bang(byval s as string) as string
declare function replace_tabs(byval s as string) as string
declare Function BuildPrintExpr(ByVal body As String) As String
declare function filter_read(byval code_line as string, byval line_num as integer, byval inside_sub as boolean = false) as string
declare function count_data_items(byval data_stmt as string) as integer
declare function op_prec(byval op as string) as integer
declare function parenthesize_expr(byval expr as string) as string
declare function filter_bedmas(byval code_line as string) as string
declare function filter_dartmouth_norm(byval s as string) as string
declare function filter_single_colon(byval s as string) as string
declare function is_builtin_str(byval ident_name as string) as boolean
declare function is_builtin_num_func(byval name_u as string) as boolean
declare function filter_array_names(byval s as string) as string
declare function filter_mat(ByVal stmt As String) As String
declare function filter_next(ByVal stmt As String) As String
declare function is_numeric_data_item(byval item as string) as boolean
declare function filter_data_quotes(byval stmt as string) as string
declare function filter_for(byval stmt as string) as string
declare function is_user_sub(byval ident_name as string) as boolean
declare function filter_x3113_intrinsics(byval stmt as string) as string
declare function find_kw_paren(byval s as string, byval kw as string, byref open_p as integer) as integer
declare sub add_ref_line(byval lbl as string)
declare function filter_ti_display_print(byval s as string) as string
declare function expand_if_block(byval s as string) as string

dim shared as integer defined_lines(2000), def_line_count = 0
dim shared as integer referenced_lines(2000), ref_line_count = 0
dim shared as string my_dim_variables(1000)
dim shared as string user_sub_names(500)
dim shared as integer user_sub_count = 0
dim shared as integer total_data_items = 0
dim shared as integer data_line_nums(1000)
dim shared as integer data_line_offsets(1000)
dim shared as integer data_line_count = 0
dim shared as integer current_option_base = 0
dim shared as boolean option_angle_deg = false
dim shared as integer when_counter = 0
dim shared as string active_def_name
dim shared as string x3113_chan_file(64)
dim shared as integer my_dim_counter = 0, output_counter, gosub_counter = 0
dim as string sub_decl_code 

dim as boolean in_sub = false, in_if_line = false
dim as string my_input

open command(1) for input  as #1

do while not eof(1)
    dim as string scan_ln
    line input #1, scan_ln
    scan_ln = trim(scan_ln)
    ' Strip optional leading line number
    dim as integer d_len = 0
    do while d_len < len(scan_ln) andalso asc(mid(scan_ln, d_len + 1, 1)) >= 48 andalso asc(mid(scan_ln, d_len + 1, 1)) <= 57
        d_len += 1
    loop
    if d_len > 0 then scan_ln = trim(mid(scan_ln, d_len + 1))
    ' Check each colon/:: separated statement on the line for SUB <name>
    if instr(ucase(scan_ln), "SUB ") > 0 then
        dim as integer sub_pos = instr(ucase(scan_ln), "SUB ")
        if cbool(sub_pos = 1) orelse cbool(mid(scan_ln, sub_pos - 1, 1) = ":") orelse cbool(mid(scan_ln, sub_pos - 1, 1) = " ") then
            dim as string after_sub = trim(mid(scan_ln, sub_pos + 4))
            dim as integer name_end = 1
            do while name_end <= len(after_sub) andalso is_ident_char(mid(after_sub, name_end, 1)) <> 0
                name_end += 1
            loop
            dim as string sname = ucase(trim(left(after_sub, name_end - 1)))
            if cbool(len(sname) > 0) andalso cbool(sname <> "END") andalso cbool(sname <> "EXIT") andalso (not is_user_sub(sname)) then
                user_sub_count += 1
                user_sub_names(user_sub_count) = sname
            end if
        end if
    end if
    if ucase(left(scan_ln, 4)) = "DEF " then
        dim as string after_def = trim(mid(scan_ln, 5))
        dim as integer dname_end = 1
        do while dname_end <= len(after_def) andalso is_ident_char(mid(after_def, dname_end, 1)) <> 0
            dname_end += 1
        loop
        dim as string dname = ucase(trim(left(after_def, dname_end - 1)))
        if len(dname) > 0 andalso (not is_user_sub(dname)) then
            user_sub_count += 1
            user_sub_names(user_sub_count) = dname
        end if
    end if
loop

seek #1, 1


open ".trans_code/xb_converted_program.bi" for output as #2
open ".trans_code/xb_converted_variables.bi" for output as #3
open ".trans_code/xb_converted_subs.bi" for output as #4
open ".trans_code/xb_converted_data.bi" for output as #5
open ".trans_code/xb_converted_declare_subs.bi" for output as #6

print #2, "' This file is for transcompiled Extended Basic Code and is over written on each new use of transcompiler"
print #3, "' This file is for transcompiled Extended Basic Variable Declarations Needed for FreeBasic Compiler"
print #4, "' This file is for transcompiled Extended Basic user defined sub procedures"
print #5, "' This file is for module-level Extended Basic DATA statements"
print #6, "' This file is for module-level Extended Basic DATA declare sub statements"

dim as string logical_line = "", next_raw = ""
dim as boolean have_pending = false, pp_skip = false

do while cbool(not eof(1)) orelse have_pending
	dim as string my_input(200), my_temp(200), stmt
	dim as integer my_counter = 0, feedback_counter = 0, seperator_location = 0, program_counter = 0

	if have_pending then
		logical_line = next_raw
		have_pending = false
	else
		line input #1, logical_line
		logical_line = trim(replace_tabs(logical_line))
	end if

	if len(logical_line) = 0 then continue do

	' Extract leading line number FIRST so REM / ! / ' lines are recorded in defined_lines()
	dim as integer num_digits = 0
	do while num_digits < len(logical_line) andalso _
	         asc(mid(logical_line, num_digits + 1, 1)) >= 48 andalso _
	         asc(mid(logical_line, num_digits + 1, 1)) <= 57
		num_digits += 1
	loop

	if num_digits > 0 then
		program_counter = val(left(logical_line, num_digits))
		logical_line = trim(mid(logical_line, num_digits + 1))
		if left(logical_line, 2) <> "!#" then logical_line = strip_inline_bang(logical_line)

		' Fold following unnumbered lines as "::" continuations
		do while not eof(1)
			line input #1, next_raw
			next_raw = trim(replace_tabs(next_raw))
			if len(next_raw) = 0 then continue do

			dim as integer first_asc = asc(left(next_raw, 1))
			if (first_asc >= 48 andalso first_asc <= 57) orelse left(next_raw, 2) = "!#" then
				have_pending = true
				exit do
			end if

			next_raw = strip_inline_bang(next_raw)
			if len(next_raw) = 0 then continue do

			if len(logical_line) > 0 then
				logical_line = logical_line + " :: " + next_raw
			else
				logical_line = next_raw
			end if
		loop

		if left(logical_line, 2) = "!#" then
			dim as string d_cmd = ucase(trim(mid(logical_line, 3)))
			if left(d_cmd, 5) = "IFDEF" then
				dim as string sym = trim(mid(d_cmd, 6))
				pp_skip = (sym <> "__FB_VERSION__" andalso sym <> "__FB_LINUX__" andalso sym <> "__FB_64BIT__")
			elseif left(d_cmd, 6) = "IFNDEF" then
				dim as string sym = trim(mid(d_cmd, 7))
				pp_skip = (sym = "__FB_VERSION__" orelse sym = "__FB_LINUX__" orelse sym = "__FB_64BIT__")
			elseif d_cmd = "ELSE" then
				pp_skip = not pp_skip
			elseif d_cmd = "ENDIF" then
				pp_skip = false
			end if
			continue do
		end if
		if pp_skip then continue do

		if left(logical_line, 2) = "!#" then
            dim as string d_cmd = ucase(trim(mid(logical_line, 3)))
            if left(d_cmd, 5) = "IFDEF" then
                dim as string sym = trim(mid(d_cmd, 6))
                pp_skip = (sym <> "__FB_VERSION__" andalso sym <> "__FB_LINUX__" andalso sym <> "__FB_64BIT__")
            elseif left(d_cmd, 6) = "IFNDEF" then
                dim as string sym = trim(mid(d_cmd, 7))
                pp_skip = (sym = "__FB_VERSION__" orelse sym = "__FB_LINUX__" orelse sym = "__FB_64BIT__")
            elseif d_cmd = "ELSE" then
                pp_skip = not pp_skip
            elseif d_cmd = "ENDIF" then
                pp_skip = false
            end if
            continue do
        end if
        if pp_skip then continue do

        ' Always record and emit labels for every numbered line (including REM, !, ', blank, or executable)
		if ucase(left(logical_line, 5)) <> "CASE " then
			def_line_count += 1
			defined_lines(def_line_count) = program_counter
			if in_sub orelse ucase(left(logical_line, 4)) = "SUB " then
				print #4, "L_"; trim(str(program_counter)); ":"
			else
				print #2, "L_"; trim(str(program_counter)); ":"
			end if
		end if



		' Skip REM/comment/blank lines after emitting their L_<line>: code label
		dim as string u_chk = ucase(logical_line)
		if len(logical_line) = 0 orelse left(logical_line, 1) = "!" orelse left(logical_line, 1) = "'" orelse _
		   u_chk = "REM" orelse left(u_chk, 4) = "REM " then
			continue do
		end if

	else
		program_counter = 0
		if left(logical_line, 2) = "!#" then
			dim as string d_cmd = ucase(trim(mid(logical_line, 3)))
			if left(d_cmd, 5) = "IFDEF" then
				dim as string sym = trim(mid(d_cmd, 6))
				pp_skip = (sym <> "__FB_VERSION__" andalso sym <> "__FB_LINUX__" andalso sym <> "__FB_64BIT__")
			elseif left(d_cmd, 6) = "IFNDEF" then
				dim as string sym = trim(mid(d_cmd, 7))
				pp_skip = (sym = "__FB_VERSION__" orelse sym = "__FB_LINUX__" orelse sym = "__FB_64BIT__")
			elseif d_cmd = "ELSE" then
				pp_skip = not pp_skip
			elseif d_cmd = "ENDIF" then
				pp_skip = false
			end if
			continue do
		end if
		if pp_skip then continue do
		logical_line = strip_inline_bang(logical_line)
		if len(logical_line) = 0 then continue do
	end if

	my_input(0) = logical_line
	feedback_counter = 0
	my_counter = 0  
	dim as boolean in_if_line = false
	
	my_input(0) = filter_ti_display_print(my_input(0))
	my_input(0) = filter_single_colon(my_input(0))
	my_input(0) = expand_if_block(my_input(0))

	my_temp(0) = filter_firstpass(my_input(0))
	seperator_location = instr(my_temp(my_counter), "::")		

	do while seperator_location > 0
		if seperator_location > 1 then
			my_temp(my_counter + 1) = trim(mid(my_temp(my_counter), seperator_location + 2))
			my_input(my_counter + 1) = trim(mid(my_input(my_counter), seperator_location + 2))

			my_temp(my_counter) = trim(left(my_temp(my_counter), seperator_location - 1))
			my_input(my_counter) = trim(left(my_input(my_counter), seperator_location - 1))
		else    				
			my_temp(my_counter) = trim(mid(my_temp(my_counter), seperator_location + 2))
			my_input(my_counter) = trim(mid(my_input(my_counter), seperator_location + 2))
		end if
		my_counter = my_counter + 1
		seperator_location = instr(my_temp(my_counter), "::")		
	loop


	' Process EACH split statement individually
	for feedback_counter = 0 to my_counter
		stmt = trim(my_input(feedback_counter))
		if len(stmt) = 0 then continue for
		if ucase(left(stmt, 5)) = "IMAGE" andalso (len(stmt) = 5 orelse mid(stmt, 6, 1) = " " orelse mid(stmt, 6, 1) = ":") then continue for

		' Normalize legal TI-99/4A variable chars (@, [, \, ]) before parsing
		stmt = filter_ti_special_vars(stmt)

		' Skip TI Extended BASIC !@P- prescan variable declaration lists (e.g. 105 @,A,A$,PG$())
		if is_prescan_var_list(stmt) then continue for

		' 0. Normalize 1964 Dartmouth spaced keywords (GO TO, GO SUB, DEF FN, SUB END, SUB EXIT)
		stmt = filter_dartmouth_norm(stmt)

		' 1. Convert ! or ' comments to FreeBASIC ' comments
		if left(stmt, 1) = "!" then
			stmt = "'" + mid(stmt, 2)
			print #2, tab(12); stmt
			continue for
		elseif left(stmt, 1) = "'" then
			print #2, tab(12); stmt
			continue for
		end if

		' 2. Strip standalone LET keyword
		seperator_location = instr(ucase(filter_firstpass(stmt)), "LET ")
		if seperator_location = 1 then
			stmt = ltrim(mid(stmt, 5))
		end if

		' 2b. Route DATA statements to module-level xb_converted_data.bi (#5)
		if ucase(left(stmt, 5)) = "DATA " then
			stmt = filter_data_quotes(stmt)
			if program_counter > 0 then
				data_line_count += 1
				data_line_nums(data_line_count) = program_counter
				data_line_offsets(data_line_count) = total_data_items
				print #5, "L_DATA_"; trim(str(program_counter)); ": "; stmt
			else
				print #5, stmt
			end if
			total_data_items += count_data_items(stmt)
			continue for
		end if

		' 3. Rewrite CALL statements to XB_Call*
		stmt = filter_xb_calls(stmt)

		' 3b. Support OPTION BASE 0 | 1 -> tracked at transpile time for DIM bounds
		if ucase(left(stmt, 12)) = "OPTION BASE " then
			dim as string base_val = trim(mid(stmt, 13))
			if base_val = "0" orelse base_val = "1" then
				current_option_base = val(base_val)
			end if
			if not in_sub then print #2, ""
			continue for
		end if

		' 3b2. Support OPTION ANGLE DEGREES | RADIANS (ANSI X3.113)
		if ucase(trim(stmt)) = "OPTION ANGLE DEGREES" then
			option_angle_deg = true
			if not in_sub then print #2, ""
			continue for
		elseif ucase(trim(stmt)) = "OPTION ANGLE RADIANS" then
			option_angle_deg = false
			if not in_sub then print #2, ""
			continue for
		end if

		' 3b3. Support WHEN EXCEPTION IN / USE / END WHEN (ANSI X3.113)
		if ucase(trim(stmt)) = "WHEN EXCEPTION IN" then
			when_counter += 1
			dim as string w_lbl = "_WHEN_USE_" + trim(str(when_counter))
			if in_sub then
				print #4, tab(4); "On Local Error Goto " + w_lbl
			else
				print #2, tab(12); "On Local Error Goto " + w_lbl
			end if
			continue for
		elseif ucase(trim(stmt)) = "USE" then
			dim as string w_lbl = "_WHEN_USE_" + trim(str(when_counter))
			dim as string e_lbl = "_WHEN_END_" + trim(str(when_counter))
			if in_sub then
				print #4, tab(4); "On Local Error Goto 0 : Goto " + e_lbl
				print #4, w_lbl + ":"
			else
				print #2, tab(12); "On Local Error Goto 0 : Goto " + e_lbl
				print #2, w_lbl + ":"
			end if
			continue for
		elseif ucase(trim(stmt)) = "END WHEN" then
			dim as string e_lbl = "_WHEN_END_" + trim(str(when_counter))
			if in_sub then
				print #4, tab(4); "On Local Error Goto 0"
				print #4, e_lbl + ":"
			else
				print #2, tab(12); "On Local Error Goto 0"
				print #2, e_lbl + ":"
			end if
			continue for
		end if

		' 3c. Hoist single-line DEF FNname(args) = expr OR multi-line DEF func(args) ... END DEF (#4)
		if ucase(left(stmt, 4)) = "DEF " then
			if instr(stmt, "=") > 0 then
				dim as string fn_code = filter_def_fn(filter_array_names(filter_variables(stmt)))
				if len(fn_code) > 0 then
					print #4, fn_code
					if not in_sub then print #2, ""
					continue for
				end if
			else
				in_sub = true
				dim as string def_sig = filter_variables(trim(mid(stmt, 5)))
				dim as integer dp1 = instr(def_sig, "(")
				dim as integer dp2 = instr(def_sig, ")")
				dim as string fn_base = iif(dp1 > 0, trim(left(def_sig, dp1 - 1)), def_sig)
				dim as string ret_t = iif(left(fn_base, 10) = "xb_string_", " As String", " As Double")
				dim as string typed_p = ""
				if dp1 > 0 andalso dp2 > dp1 + 1 then
					dim as string raw_p = trim(mid(def_sig, dp1 + 1, dp2 - dp1 - 1))
					dim as string p_item = ""
					for pk as integer = 1 to len(raw_p) + 1
						dim as string pch = iif(pk <= len(raw_p), mid(raw_p, pk, 1), ",")
						if pch = "," then
							p_item = trim(p_item)
							if len(p_item) > 0 then
								if len(typed_p) > 0 then typed_p += ", "
								if left(p_item, 10) = "xb_string_" then
									typed_p += "ByVal " + p_item + " As String"
								elseif left(p_item, 7) = "xb_int_" then
									typed_p += "ByVal " + p_item + " As Integer"
								else
									typed_p += "ByVal " + p_item + " As Double"
								end if
							end if
							p_item = ""
						else
							p_item += pch
						end if
					next pk
				end if
				active_def_name = ucase(fn_base)
				print #4, "Function " + fn_base + "(" + typed_p + ")" + ret_t
				if not in_sub then print #2, ""
				continue for
			end if
		end if

		' 4. Hoist DIM array statements (supports comma-separated multi-DIM & OPTION BASE)
		if ucase(left(stmt, 4)) = "DIM " then
			dim as string raw_list = trim(mid(stmt, 5))
			dim as string item = ""
			dim as integer d_depth = 0
			for k as integer = 1 to len(raw_list) + 1
				dim as string ch = iif(k <= len(raw_list), mid(raw_list, k, 1), ",")
				if ch = "(" then d_depth += 1
				if ch = ")" then d_depth -= 1
				if ch = "," andalso d_depth = 0 then
					dim as string dim_body = trim(item)
					if len(dim_body) > 0 then
						if current_option_base = 1 then
							dim as integer p1 = instr(dim_body, "(")
							dim as integer p2 = instr(dim_body, ")")
							if p1 > 0 andalso p2 > p1 + 1 then
								dim as string raw_dims = mid(dim_body, p1 + 1, p2 - p1 - 1)
								dim as string new_dims = "", d_part = ""
								for d_i as integer = 1 to len(raw_dims) + 1
									dim as string dc = iif(d_i <= len(raw_dims), mid(raw_dims, d_i, 1), ",")
									if dc = "," then
										d_part = trim(d_part)
										if len(d_part) > 0 then
											if len(new_dims) > 0 then new_dims += ", "
											if instr(ucase(d_part), " TO ") = 0 then
												new_dims += "1 To " + d_part
											else
												new_dims += d_part
											end if
										end if
										d_part = ""
									else
										d_part += dc
									end if
								next d_i
								dim_body = left(dim_body, p1) + new_dims + mid(dim_body, p2)
							end if
						end if
						dim as string decl = "DIM SHARED " + dim_body
						if instr(ucase(decl), " AS ") = 0 then
							if instr(decl, "$") > 0 then
								decl += " AS STRING"
							elseif instr(decl, "%") > 0 then
								decl += " AS INTEGER"
							else
								decl += " AS DOUBLE"
							end if
						end if
						decl = filter_variables(decl)
						decl = filter_array_names(decl)
						dim as integer sp_a = instr(12, decl, "(")
						dim as string raw_arr_id = iif(sp_a > 12, lcase(trim(mid(decl, 12, sp_a - 12))), "")
						dim as boolean replaced_auto = false
						if len(raw_arr_id) > 0 then
							for d_chk as integer = 1 to my_dim_counter
								if instr(lcase(my_dim_variables(d_chk)), " " + raw_arr_id + "(") > 0 then
									my_dim_variables(d_chk) = decl
									replaced_auto = true
									exit for
								end if
							next d_chk
						end if
						if not replaced_auto then
							my_dim_counter += 1
							my_dim_variables(my_dim_counter) = decl
						end if
					end if
					item = ""
				else
					item += ch
				end if
			next k
			if not in_sub then print #2, ""
			continue for
		end if

		' 5. Filter $ string variables -> xb_string_* and arrays -> xb_arr_*
		stmt = filter_variables(stmt)
		stmt = filter_reserved_num_vars(stmt)
		if ucase(left(stmt, 4)) <> "SUB " andalso ucase(left(stmt, 5)) <> "CALL " then stmt = filter_array_names(stmt)
		stmt = filter_x3113_intrinsics(stmt)

		' 5b. Extract user SUB ... SUBEND definitions to xb_converted_subs.bi (#4)
		if ucase(left(stmt, 4)) = "SUB " then
			stmt = "SUB xb_sub_" + ltrim(mid(stmt, 5))
			in_sub = true
			dim as integer p1 = instr(stmt, "(")
			dim as integer p2 = instr(stmt, ")")
			if p1 > 0 andalso p2 > p1 + 1 then
				dim as string raw_params = trim(mid(stmt, p1 + 1, p2 - p1 - 1))
				dim as string typed_params = "", part = ""
				for k as integer = 1 to len(raw_params) + 1
					dim as string ch = iif(k <= len(raw_params), mid(raw_params, k, 1), ",")
					if ch = "," then
						part = trim(part)
						if len(part) > 0 then
							if len(typed_params) > 0 then typed_params += ", "
							if left(part, 10) = "xb_string_" then
								typed_params += "ByRef " + part + " As String"
							elseif left(part, 7) = "xb_int_" then
								typed_params += "ByRef " + part + " As Integer"
							else
								typed_params += "ByRef " + part + " As Double"
							end if
						end if
						part = ""
					else
						part += ch
					end if
				next k
				stmt = left(stmt, p1) + typed_params + ")"
			end if
			print #4, stmt
			print #6,  "Declare " + stmt 
			
			if not in_sub then print #2, ""
			continue for
		end if

		' 5c. Expand comma multi-assignments & enforce explicit BEDMAS parentheses
		stmt = filter_multi_assign(stmt)
		stmt = filter_reserved_num_vars(stmt)
		stmt = filter_next(stmt)
		stmt = filter_bedmas(stmt)
		
		' 6. Collect all remaining numeric variables -> dim as double
		stmt = filter_for(stmt)
'		stmt = filter_mat(stmt)		' moved to below filter_fot
		stmt = filter_mat(stmt)
		collect_double_variables(stmt)
						
		' 6b. Convert '&' to '+' and rewrite DISPLAY AT / ACCEPT AT
		stmt = filter_display_accept(stmt)
		
		' 7. Rewrite file I/O, console INPUT, READ, PRINT, and jumps
		stmt = filter_file_io(stmt)
		stmt = filter_console_input(stmt)
		stmt = filter_read(stmt, program_counter, in_sub)
	
		' 7a. Rewrite GOSUB, RETURN, GOTO, and THEN/ELSE <linenum>
		stmt = filter_print(stmt)
		stmt = filter_jumps(stmt)

		' 7b. Close SUB on SUBEND / END SUB and DEF on END DEF, translate SUBEXIT, and route body lines to #4
		if ucase(trim(stmt)) = "END DEF" then
			active_def_name = ""
			print #4, "End Function"
			print #4, ""
			in_sub = false
			continue for
		end if
		if in_sub andalso len(active_def_name) > 0 then
			dim as string t_def = trim(stmt)
			if ucase(left(t_def, len(active_def_name))) = active_def_name then
				dim as string after_fn = ltrim(mid(t_def, len(active_def_name) + 1))
				if left(after_fn, 1) = "=" then
					stmt = "Function " + after_fn
				end if
			end if
		end if
		if ucase(trim(stmt)) = "SUBEND" orelse ucase(trim(stmt)) = "END SUB" then
			print #4, "End Sub"
			print #4, ""
			in_sub = false
			continue for
		end if

		if in_sub then
			dim as integer se_pos = 1
			dim as boolean se_q = false

			do while se_pos <= len(stmt)
			dim as string c_se = mid(stmt, se_pos, 1)
			if c_se = chr(34) then
			    se_q = not se_q
			elseif (not se_q) andalso ucase(mid(stmt, se_pos, 7)) = "SUBEXIT" then
			    dim as string prev_se = iif(se_pos > 1, mid(stmt, se_pos - 1, 1), " ")
			    dim as string next_se = iif(se_pos + 7 <= len(stmt), mid(stmt, se_pos + 7, 1), " ")
			    if (not is_ident_char(prev_se)) andalso (not is_ident_char(next_se)) then
				stmt = left(stmt, se_pos - 1) + "Exit Sub" + mid(stmt, se_pos + 7)
				se_pos += 8
				continue do
			    end if
			end if
			se_pos += 1
			loop
			print #4, tab(4); stmt
		else
			' 8. Write final statement (guard IEEE-754 / 0 inside WHEN EXCEPTION blocks)
			if when_counter > 0 andalso (instr(stmt, "/ 0") > 0 orelse instr(stmt, "/0") > 0) then
				stmt = stmt + " : Error 11"
			end if
			print #2, tab(12); stmt
		end if
	next
loop


print #2, ""
print #3, tab(4); "dim shared as integer gosub_stack(64)"
print #3, tab(4); "dim shared as integer gosub_sp = 0"
print #3, tab(4); "dim shared as integer xb_data_cursor = 0"
print #3, tab(4); "const XB_DATA_TOTAL = "; trim(str(total_data_items))

for output_counter = 1 to my_dim_counter
	print #3, tab(4); my_dim_variables(output_counter)
next

if ref_line_count > 0 then
    dim as boolean has_missing = false
    for r_i as integer = 1 to ref_line_count
        dim as integer tgt = referenced_lines(r_i)
        dim as boolean found = false
        for d_i as integer = 1 to def_line_count
            if defined_lines(d_i) = tgt then found = true : exit for
        next d_i
        if not found then
            if not has_missing then
                print #2, "    goto L_PROGRAM_EXIT"
                has_missing = true
            end if
            print #2, "L_"; trim(str(tgt)); ": goto L_PROGRAM_EXIT"
        end if
    next r_i
end if

if gosub_counter > 0 then
    print #2, "    goto L_PROGRAM_EXIT"
    print #2, "L_GOSUB_RETURN:"
    print #2, "    if gosub_sp > 0 then"
    print #2, "        dim as integer ret_id = gosub_stack(gosub_sp)"
    print #2, "        gosub_sp -= 1"
    print #2, "        select case ret_id"
    for output_counter = 1 to gosub_counter
        print #2, "            case "; trim(str(output_counter)); " : goto L_RET_"; trim(str(output_counter))
    next
    print #2, "        end select"
    print #2, "    end if"
'    print #2, "L_PROGRAM_EXIT:"
end if

close

if data_line_count > 0 then
    dim as string post_files(1 to 2) = { _
        "/opt/xbc/.trans_code/xb_converted_program.bi", _
        "/opt/xbc/.trans_code/xb_converted_subs.bi" _
    }
    for pf as integer = 1 to 2
        if open(post_files(pf) for input as #6) = 0 then
            dim as string all_lines()
            dim as integer line_cnt = 0
            dim as boolean changed = false
            do while not eof(6)
                line_cnt += 1
                redim preserve all_lines(1 to line_cnt)
                line input #6, all_lines(line_cnt)
                dim as integer rpos = instr(all_lines(line_cnt), "Restore L_DATA_")
                if rpos > 0 then
                    dim as integer nstart = rpos + 15
                    dim as integer nend = nstart
                    do while nend <= len(all_lines(line_cnt)) andalso _
                             asc(mid(all_lines(line_cnt), nend, 1)) >= 48 andalso _
                             asc(mid(all_lines(line_cnt), nend, 1)) <= 57
                        nend += 1
                    loop
                    if nend > nstart then
                        dim as integer tnum = val(mid(all_lines(line_cnt), nstart, nend - nstart))
                        dim as integer mapped_line = data_line_nums(data_line_count)
                        dim as integer mapped_off = data_line_offsets(data_line_count)
                        for d_i as integer = 1 to data_line_count
                            if data_line_nums(d_i) >= tnum then
                                mapped_line = data_line_nums(d_i)
                                mapped_off = data_line_offsets(d_i)
                                exit for
                            end if
                        next d_i
                        if mapped_line <> tnum then
                            dim as string old_str = "Restore L_DATA_" + trim(str(tnum)) + " : xb_data_cursor = 0"
                            dim as string new_str = "Restore L_DATA_" + trim(str(mapped_line)) + " : xb_data_cursor = " + trim(str(mapped_off))
                            dim as integer opos = instr(all_lines(line_cnt), old_str)
                            if opos > 0 then
                                all_lines(line_cnt) = left(all_lines(line_cnt), opos - 1) + new_str + mid(all_lines(line_cnt), opos + len(old_str))
                                changed = true
                            end if
                        end if
                    end if
                end if
            loop
            close #6
            if changed then
                open post_files(pf) for output as #6
                for li as integer = 1 to line_cnt
                    print #6, all_lines(li)
                next li
                close #6
            end if
        end if
    next pf
end if

end

function filter_ti_special_vars(byval s as string) as string
    dim as string res = ""
    dim as boolean in_q = false
    for i as integer = 1 to len(s)
        dim as string ch = mid(s, i, 1)
        if ch = chr(34) then
            in_q = not in_q
            res += ch
        elseif not in_q then
            select case ch
                case "@" : res += "xb_ti_at"
                case "[" : res += "xb_ti_lbrk"
                case "\" : res += "xb_ti_bslash"
                case "]" : res += "xb_ti_rbrk"
                case "_"
                    dim as string prev_u = iif(i > 1, mid(s, i - 1, 1), " ")
                    dim as string next_u = iif(i < len(s), mid(s, i + 1, 1), " ")
                    if (not is_ident_char(prev_u)) andalso (not is_ident_char(next_u)) then
                        res += "xb_ti_under"
                    else
                        res += "_"
                    end if
                case else : res += ch
            end select
        else
            res += ch
        end if
    next i
    return res
end function

function is_prescan_var_list(byval s as string) as boolean
    dim as string t = trim(s)
    if len(t) = 0 orelse instr(t, ",") = 0 then return false
    if instr(t, "=") > 0 orelse instr(t, " ") > 0 orelse instr(t, ":") > 0 orelse instr(t, chr(34)) > 0 then return false
    dim as string item = ""
    dim as integer depth = 0
    for i as integer = 1 to len(t) + 1
        dim as string ch = iif(i <= len(t), mid(t, i, 1), ",")
        if ch = "(" then
            depth += 1
            item += ch
        elseif ch = ")" then
            depth -= 1
            item += ch
        elseif ch = "," andalso depth = 0 then
            item = trim(item)
            if len(item) = 0 then return false
            if right(item, 2) = "()" then item = left(item, len(item) - 2)
            if right(item, 1) = "$" orelse right(item, 1) = "%" then item = left(item, len(item) - 1)
            if len(item) = 0 then return false
            for k as integer = 1 to len(item)
                if not is_ident_char(mid(item, k, 1)) then return false
            next k
            item = ""
        else
            item += ch
        end if
    next i
    return true
end function

function filter_jumps(byval code_line as string) as string
    dim as string trimmed = trim(code_line)
    dim as string u = ucase(trimmed)
    dim as string target_lbl, before_kw, after_kw
    dim as integer pos_idx, tok_end, call_id
    dim as boolean in_quotes

    if left(trimmed, 1) = "'" orelse left(u, 4) = "REM " then
        return code_line
    end if

    ' 0. Support WHEN <cond> -> IF <cond> THEN (if not already ending with THEN)
    if ucase(left(trimmed, 5)) = "WHEN " andalso instr(ucase(trimmed), " THEN") = 0 then
        trimmed = "IF " + trim(mid(trimmed, 6)) + " THEN"
    end if

    ' 0a. ON ERROR GOTO <line|label> / ON ERROR STOP
    if ucase(left(trimmed, 9)) = "ON ERROR " then
        dim as string err_arg = trim(mid(trimmed, 10))
        if ucase(err_arg) = "STOP" then
            return "xbErrorTrapActive = 0 : On Error Goto 0"
        else
            dim as string e_lbl = err_arg
            if ucase(left(e_lbl, 5)) = "GOTO " then e_lbl = trim(mid(e_lbl, 6))
            dim as string fb_elbl = iif(val(e_lbl) > 0, "L_" + trim(str(val(e_lbl))), e_lbl)
            return "xbErrorTrapActive = 1 : On Error Goto " + fb_elbl
        end if
    end if

    ' 0b. ON WARNING / ON BREAK compatibility directives
    if ucase(left(trimmed, 11)) = "ON WARNING " orelse ucase(left(trimmed, 9)) = "ON BREAK " then
        return "' " + trimmed
    end if

    ' 1. Rewrite RETURN [linenum|label] -> error-recovery jump, or plain RETURN -> goto L_GOSUB_RETURN
    in_quotes = false
    pos_idx = 1
    do while pos_idx <= len(trimmed)
        dim as string ch = mid(trimmed, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 6)) = "RETURN" then
            dim as string prev_c = iif(pos_idx > 1, mid(trimmed, pos_idx - 1, 1), " ")
            dim as string next_c = iif(pos_idx + 6 <= len(trimmed), mid(trimmed, pos_idx + 6, 1), " ")
            if (not is_ident_char(prev_c)) andalso (not is_ident_char(next_c)) then
                dim as integer scan_r = pos_idx + 6
                do while scan_r <= len(trimmed) andalso mid(trimmed, scan_r, 1) = " "
                    scan_r += 1
                loop
                dim as integer r_start = scan_r
                do while scan_r <= len(trimmed) andalso is_ident_char(mid(trimmed, scan_r, 1))
                    scan_r += 1
                loop
                dim as string ret_target = mid(trimmed, r_start, scan_r - r_start)
                if len(ret_target) > 0 andalso ucase(ret_target) <> "ELSE" then
                    dim as string fb_rtarget = iif(val(ret_target) > 0, "L_" + ret_target, ret_target)
                    dim as string rep_str = "xbLastErr = 0 : goto " + fb_rtarget
                    trimmed = left(trimmed, pos_idx - 1) + rep_str + mid(trimmed, scan_r)
                    pos_idx += len(rep_str)
                else
                    trimmed = left(trimmed, pos_idx - 1) + "goto L_GOSUB_RETURN" + mid(trimmed, pos_idx + 6)
                    pos_idx += 19
                end if
                continue do
            end if
        end if
        pos_idx += 1
    loop

    ' 1b. Rewrite ON <expr> GOTO l1, l2, ... and ON <expr> GOSUB l1, l2, ...
    in_quotes = false
    pos_idx = 1
    do while pos_idx <= len(trimmed)
        dim as string ch = mid(trimmed, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 3)) = "ON " then
            dim as string prev_c = iif(pos_idx > 1, mid(trimmed, pos_idx - 1, 1), " ")
            if not is_ident_char(prev_c) then
                dim as integer scan_p = pos_idx + 3, kw_pos = 0
                dim as string jump_kind = ""
                dim as boolean q_on = false
                do while scan_p <= len(trimmed)
                    dim as string sc = mid(trimmed, scan_p, 1)
                    if sc = chr(34) then
                        q_on = not q_on
                    elseif not q_on then
                        if ucase(mid(trimmed, scan_p, 6)) = " GOSUB" then
                            kw_pos = scan_p + 1 : jump_kind = "GOSUB" : exit do
                        elseif ucase(mid(trimmed, scan_p, 5)) = " GOTO" then
                            kw_pos = scan_p + 1 : jump_kind = "GOTO" : exit do
                        end if
                    end if
                    scan_p += 1
                loop

                dim as string on_expr = trim(mid(trimmed, pos_idx + 3, kw_pos - (pos_idx + 3)))
                if kw_pos > 0 andalso ucase(on_expr) <> "ERROR" then
                    dim as integer list_start = kw_pos + len(jump_kind)
                    dim as string raw_list = trim(mid(trimmed, list_start))
                    dim as string rebuilt = "Select Case Int((" + on_expr + !") + 0.5)\n"
                    dim as integer case_idx = 0, item_start = 1, k = 1
                    do while k <= len(raw_list) + 1
                        dim as string ck = iif(k <= len(raw_list), mid(raw_list, k, 1), ",")
                        if ck = "," then
                            dim as string lbl = trim(mid(raw_list, item_start, k - item_start))
                            if len(lbl) > 0 then
                                case_idx += 1
                                dim as string fb_lbl = iif(val(lbl) > 0, "L_" + lbl, lbl)
                                add_ref_line(lbl)

                                if jump_kind = "GOTO" then
                                    rebuilt += "Case " + trim(str(case_idx)) + " : goto " + fb_lbl + !"\n"
                                else
                                    gosub_counter += 1
                                    call_id = gosub_counter
                                    rebuilt += "Case " + trim(str(case_idx)) + " : gosub_sp += 1 : gosub_stack(gosub_sp) = " + _
                                               trim(str(call_id)) + " : goto " + fb_lbl + !" :\nL_RET_" + trim(str(call_id)) + !":\n"
                                end if
                            end if
                            item_start = k + 1
                        end if
                        k += 1
                    loop
                    rebuilt += "End Select"
                    trimmed = left(trimmed, pos_idx - 1) + rebuilt
                    return trimmed
                end if
            end if
        end if
        pos_idx += 1
    loop
    
    ' 2. THEN <linenum> and ELSE <linenum> -> THEN goto L_<linenum> / ELSE goto L_<linenum>
    dim as string kws(1) = {"THEN", "ELSE"}
    dim as integer k_idx
    for k_idx = 0 to 1
        in_quotes = false
        pos_idx = 1
        do while pos_idx <= len(trimmed)
            dim as string ch = mid(trimmed, pos_idx, 1)
            if ch = chr(34) then
                in_quotes = not in_quotes
            elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 4)) = kws(k_idx) then
                dim as string prev_c = iif(pos_idx > 1, mid(trimmed, pos_idx - 1, 1), " ")
                dim as string next_c = iif(pos_idx + 4 <= len(trimmed), mid(trimmed, pos_idx + 4, 1), " ")
                if cbool(not is_ident_char(prev_c)) andalso cbool(next_c = " " orelse next_c = !"\n") then
                    before_kw = left(trimmed, pos_idx + 3)
                    tok_end = pos_idx + 4
                    do while tok_end <= len(trimmed) andalso (mid(trimmed, tok_end, 1) = " " orelse mid(trimmed, tok_end, 1) = !"\n")
                        tok_end += 1
                    loop
                    dim as integer tok_start = tok_end
                    do while tok_end <= len(trimmed) andalso (asc(mid(trimmed, tok_end, 1)) >= 48 and asc(mid(trimmed, tok_end, 1)) <= 57)
                        tok_end += 1
                    loop
                    target_lbl = mid(trimmed, tok_start, tok_end - tok_start)
                    after_kw = mid(trimmed, tok_end)

                    if len(target_lbl) > 0 then
                        dim as string norm_lbl = trim(str(val(target_lbl)))
                        add_ref_line(norm_lbl)
                        trimmed = before_kw + " goto L_" + norm_lbl + after_kw
                        pos_idx = len(before_kw) + 8 + len(norm_lbl)
                        continue do
                    end if
                end if
            end if
            pos_idx += 1
        loop
    next k_idx

    ' 3. GOSUB <linenum|label> (both standalone and after THEN/ELSE)
    dim as boolean had_gosub = false
    in_quotes = false
    pos_idx = 1
    do while pos_idx <= len(trimmed)
        dim as string ch = mid(trimmed, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 6)) = "GOSUB " then
            before_kw = left(trimmed, pos_idx - 1)
            tok_end = pos_idx + 6
            do while tok_end <= len(trimmed) andalso mid(trimmed, tok_end, 1) = " "
                tok_end += 1
            loop
            dim as integer tok_start = tok_end
            do while tok_end <= len(trimmed) andalso is_ident_char(mid(trimmed, tok_end, 1))
                tok_end += 1
            loop
            target_lbl = mid(trimmed, tok_start, tok_end - tok_start)
            after_kw = mid(trimmed, tok_end)

            if len(target_lbl) > 0 then
                dim as string fb_target = iif(val(target_lbl) > 0, "L_" + target_lbl, target_lbl)
                add_ref_line(target_lbl)
                gosub_counter += 1
                call_id = gosub_counter
                dim as string call_code = "gosub_sp += 1 : gosub_stack(gosub_sp) = " + trim(str(call_id)) + _
                                          " : goto " + fb_target + !" :\nL_RET_" + trim(str(call_id)) + ":"
                trimmed = before_kw + call_code + after_kw
                pos_idx = len(before_kw) + len(call_code) + 1
                had_gosub = true
                continue do
            end if
        end if
        pos_idx += 1
    loop

    ' If a single-line IF expanded a GOSUB onto new lines, flatten it recursively with conditional GOTO
    if had_gosub andalso ucase(left(trimmed, 3)) = "IF " then
        dim as integer then_pos = 0, else_pos = 0
        in_quotes = false
        pos_idx = 4
        do while pos_idx <= len(trimmed)
            dim as string ch = mid(trimmed, pos_idx, 1)
            if ch = chr(34) then
                in_quotes = not in_quotes
            elseif not in_quotes then
                if then_pos = 0 andalso ucase(mid(trimmed, pos_idx, 6)) = " THEN " then
                    then_pos = pos_idx
                elseif then_pos > 0 andalso else_pos = 0 andalso _
		       (ucase(mid(trimmed, pos_idx, 6)) = " ELSE " orelse ucase(mid(trimmed, pos_idx, 6)) = !"\nELSE ") then
	        else_pos = pos_idx
                    exit do
                end if
            end if
            pos_idx += 1
        loop

        if then_pos > 0 then
            static as integer skip_counter = 0
            dim as string cond_expr = trim(mid(trimmed, 4, then_pos - 4))
            dim as string then_body = iif(else_pos > 0, _
                filter_jumps(trim(mid(trimmed, then_pos + 6, else_pos - (then_pos + 6)))), _
                filter_jumps(trim(mid(trimmed, then_pos + 6))))
            dim as string else_body = iif(else_pos > 0, filter_jumps(trim(mid(trimmed, else_pos + 6))), "")

            skip_counter += 1
            dim as string skip_lbl = "L_SKIP_" + trim(str(skip_counter))
            if len(else_body) > 0 then
                skip_counter += 1
                dim as string end_lbl = "L_SKIP_" + trim(str(skip_counter))
                trimmed = "IF NOT (" + cond_expr + ") THEN goto " + skip_lbl + !"\n" + _
                          then_body + !"\ngoto " + end_lbl + !"\n" + _
                          skip_lbl + !":\n" + else_body + !"\n" + end_lbl + ":"
            else
                trimmed = "IF NOT (" + cond_expr + ") THEN goto " + skip_lbl + !"\n" + _
                          then_body + !"\n" + skip_lbl + ":"
            end if
        end if
    end if
    
    ' 4. GOTO <linenum|label> -> goto L_<linenum> or goto <label>
    in_quotes = false
    pos_idx = 1
    do while pos_idx <= len(trimmed)
        dim as string ch = mid(trimmed, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 5)) = "GOTO " then
            before_kw = left(trimmed, pos_idx - 1)
            tok_end = pos_idx + 5
            do while tok_end <= len(trimmed) andalso mid(trimmed, tok_end, 1) = " "
                tok_end += 1
            loop
            dim as integer tok_start = tok_end
            do while tok_end <= len(trimmed) andalso is_ident_char(mid(trimmed, tok_end, 1))
                tok_end += 1
            loop
            target_lbl = mid(trimmed, tok_start, tok_end - tok_start)
            after_kw = mid(trimmed, tok_end)

            if len(target_lbl) > 0 then
                dim as string fb_target = iif(val(target_lbl) > 0, "L_" + trim(str(val(target_lbl))), target_lbl)
                add_ref_line(target_lbl)
                trimmed = before_kw + "goto " + fb_target + after_kw
                pos_idx = len(before_kw) + 5 + len(fb_target)
                continue do
            end if
        end if
        pos_idx += 1
    loop

    ' 5. RESTORE [linenum|label] -> Restore L_DATA_<linenum> or Restore <label>
    in_quotes = false
    pos_idx = 1
    do while pos_idx <= len(trimmed)
        dim as string ch = mid(trimmed, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ucase(mid(trimmed, pos_idx, 7)) = "RESTORE" then
            dim as string prev_c = iif(pos_idx > 1, mid(trimmed, pos_idx - 1, 1), " ")
            dim as string next_c = iif(pos_idx + 7 <= len(trimmed), mid(trimmed, pos_idx + 7, 1), " ")
            if (not is_ident_char(prev_c)) andalso (not is_ident_char(next_c)) then
                before_kw = left(trimmed, pos_idx - 1)
                tok_end = pos_idx + 7
                do while tok_end <= len(trimmed) andalso mid(trimmed, tok_end, 1) = " "
                    tok_end += 1
                loop
                dim as integer tok_start = tok_end
                do while tok_end <= len(trimmed) andalso is_ident_char(mid(trimmed, tok_end, 1))
                    tok_end += 1
                loop
                target_lbl = mid(trimmed, tok_start, tok_end - tok_start)
                after_kw = mid(trimmed, tok_end)

                if len(target_lbl) > 0 then
                    dim as string fb_target = iif(val(target_lbl) > 0, "L_DATA_" + target_lbl, target_lbl)
                    dim as integer restored_idx = 0
                    dim as integer target_num = val(target_lbl)
                    
                    if target_num > 0 then
                        for d_i as integer = 1 to data_line_count
                            if data_line_nums(d_i) >= target_num then
                                restored_idx = data_line_offsets(d_i)
                                fb_target = "L_DATA_" + trim(str(data_line_nums(d_i)))
                                exit for
                            end if
                        next d_i
                    end if

                    dim as string rep_rest = "Restore " + fb_target + " : xb_data_cursor = " + trim(str(restored_idx))
                    trimmed = before_kw + rep_rest + after_kw
                    pos_idx = len(before_kw) + len(rep_rest) + 1
                else
                    dim as string rep_rest = "Restore : xb_data_cursor = 0"
                    trimmed = before_kw + rep_rest + after_kw
                    pos_idx = len(before_kw) + len(rep_rest) + 1
                end if

                continue do
            end if
        end if
        pos_idx += 1
    loop

    if ucase(trimmed) = "END" or ucase(trimmed) = "BYE" or ucase(trimmed) = "STOP" then
        trimmed = "goto L_PROGRAM_EXIT"
    end if

    return trimmed
end function

function filter_firstpass (byval my_text as string) as string
	dim as integer my_pos = 0
	dim as boolean inside_quotes = false
	dim as string  my_output = "", my_character = ""
	
	my_text = trim(my_text)
	
	for my_pos = 1 to len(my_text)
		my_character = mid(my_text, my_pos, 1)
		if my_character = chr(34) then
			if inside_quotes = false then
				inside_quotes = true
			else
				inside_quotes = false
			end if
			my_output = my_output + my_character
		else
			if inside_quotes = true then
				my_output = my_output + " "
			else
				my_output = my_output + my_character
			end if
		end if
	next
	return my_output
end function

' Helper: Returns true if character is valid in a BASIC identifier (A-Z, a-z, 0-9, _)
function is_ident_char(byval ch as string) as boolean
    if len(ch) = 0 then return false
    dim as integer c = asc(ch)
    return (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or (c = 95)
end function

' Helper: Checks if identifier is a built-in XBasic/FreeBASIC string function/variable
function is_builtin_str(byval ident_name as string) as boolean
    dim as string builtins = "|BIN|CHR|COMMAND|DATE|DIR|ENVIRON|ERROR|FORMAT|" + _
                             "HEX|INC|DEC|INLINE|INKEY|INPUT|LCASE|LCLIP|LEFT|" + _
                             "LJUST|LSET|LTRIM|MID|MKB|MKD|MKI|MKL|MKQ|MKS|" + _
                             "NULL|OCT|OCTO|RIGHT|RCLIP|RJUST|RSET|RTRIM|RPT|SEG|" + _
                             "SPACE|STR|STRING|STUFF|TIME|TRIM|UCASE|VERSION|"
                             
    return instr(builtins, "|" + ucase(ident_name) + "|") > 0
end function

function filter_variables (byval my_text as string) as string
    dim as integer pos_idx, start_pos, i
    dim as string my_filtered_text, ident_name, ch, decl_stmt, next_ch, prefixed_name
    dim as boolean in_quotes, is_duplicate, is_array
    
    ' Keep original text inside quotes intact
    my_filtered_text = trim(my_text)
    in_quotes = false
    pos_idx = 1
    
    do while pos_idx <= len(my_filtered_text)
        ch = mid(my_filtered_text, pos_idx, 1)
        
        if ch = chr(34) then
            in_quotes = not in_quotes
            pos_idx += 1
            continue do
        end if
        
        ' Process $ ONLY when outside of double quotes
        if (ch = "$") and (not in_quotes) then
            start_pos = pos_idx - 1
            do while start_pos > 0 andalso is_ident_char(mid(my_filtered_text, start_pos, 1))
                start_pos -= 1
            loop
            
            ident_name = mid(my_filtered_text, start_pos + 1, pos_idx - start_pos - 1)
            
            if len(ident_name) > 0 then
                dim as integer look_p = pos_idx + 1
                do while look_p <= len(my_filtered_text) andalso mid(my_filtered_text, look_p, 1) = " "
                    look_p += 1
                loop
                next_ch = mid(my_filtered_text, look_p, 1)
                is_array = (next_ch = "(")
                
                dim as string zero_arg_builtins = "|INKEY|DATE|TIME|VERSION|ENVIRON|COMMAND|DIR|"
                dim as boolean treat_as_builtin = _
                	cbool(is_builtin_str(ident_name)) andalso _
                	(cbool(is_array) orelse cbool(instr(zero_arg_builtins, "|" + ucase(ident_name) + "|") > 0))
                
                if ucase(ident_name) = "ERR" then
                    my_filtered_text = left(my_filtered_text, start_pos) + "xb_err()" + mid(my_filtered_text, pos_idx + 1)
                    pos_idx = start_pos + 8
                    continue do
                   
                elseif not treat_as_builtin then
                    ' Prefix user string variables with xb_string_ in BOTH the code and DIM list
                    prefixed_name = "xb_string_" + ident_name
                    my_filtered_text = left(my_filtered_text, start_pos) + prefixed_name + mid(my_filtered_text, pos_idx + 1)
                    pos_idx = start_pos + len(prefixed_name) + 1
                    
                    if not is_array then
                        decl_stmt = "dim shared as string " + prefixed_name
                        is_duplicate = false
                        
                        for i = 1 to my_dim_counter
                            if lcase(my_dim_variables(i)) = lcase(decl_stmt) then
                                is_duplicate = true
                                exit for
                            end if
                        next i
                        
                        if not is_duplicate then
                            my_dim_counter += 1
                            my_dim_variables(my_dim_counter) = decl_stmt
                        end if
                    end if
                    continue do
                end if
            end if
            
            ' Strip $ from built-in functions (LEFT$, CHR$, SEG$, RPT$, etc.)
            my_filtered_text = left(my_filtered_text, pos_idx - 1) + mid(my_filtered_text, pos_idx + 1)
        elseif (ch = "%") and (not in_quotes) then
            start_pos = pos_idx - 1
            do while start_pos > 0 andalso is_ident_char(mid(my_filtered_text, start_pos, 1))
                start_pos -= 1
            loop
            
            ident_name = mid(my_filtered_text, start_pos + 1, pos_idx - start_pos - 1)
            if len(ident_name) > 0 then
                dim as integer look_p2 = pos_idx + 1
                do while look_p2 <= len(my_filtered_text) andalso mid(my_filtered_text, look_p2, 1) = " "
                    look_p2 += 1
                loop
                next_ch = mid(my_filtered_text, look_p2, 1)
                is_array = (next_ch = "(")
                prefixed_name = "xb_int_" + ident_name
                my_filtered_text = left(my_filtered_text, start_pos) + prefixed_name + mid(my_filtered_text, pos_idx + 1)
                pos_idx = start_pos + len(prefixed_name) + 1
                
                if not is_array then
                    decl_stmt = "dim shared as integer " + prefixed_name
                    is_duplicate = false
                    for i = 1 to my_dim_counter
                        if lcase(my_dim_variables(i)) = lcase(decl_stmt) then
                            is_duplicate = true
                            exit for
                        end if
                    next i
                    if not is_duplicate then
                        my_dim_counter += 1
                        my_dim_variables(my_dim_counter) = decl_stmt
                    end if
                end if
                continue do
            end if
    		pos_idx += 1
		else
            pos_idx += 1
        end if
    loop
    
    return my_filtered_text
end function

' Helper: Maps a TI Extended BASIC / ABASIC CALL name to its runtime Sub name
function map_xb_call_name(byval raw_name as string, byval is_sprite_color as boolean) as string
	select case ucase(raw_name)
		' 1. Screen, Characters & Tiles (TI-99/4A VDP)
		case "CLEAR"     : return "XB_CallClear"
		case "SCREEN"    : return "XB_CallScreen"
		case "COLOR"
			if is_sprite_color then
				return "XB_CallSpriteColor"
			else
				return "XB_CallColor"
			end if
		case "SPRITECOLOR" : return "XB_CallSpriteColor"
		case "CHAR"      : return "XB_CallChar"
		case "CHARPAT"   : return "XB_CallCharpat"
		case "CHARSET"   : return "XB_CallCharset"
		case "HCHAR"     : return "XB_CallHChar"
		case "VCHAR"     : return "XB_CallVChar"
		case "GCHAR"     : return "XB_CallGChar"
		case "FORECOLOR" : return "XB_CallForecolor"
		case "BACKCOLOR" : return "XB_CallBackcolor"
		
		' 2. Sprites & Collision
		case "SPRITE"    : return "XB_CallSprite"
		case "MOTION"    : return "XB_CallMotion"
		case "POSITION"  : return "XB_CallPosition"
		case "LOCATE"    : return "XB_CallLocate"
		case "PATTERN"   : return "XB_CallPattern"
		case "DELSPRITE" : return "XB_CallDelsprite"
		case "COINC"     : return "XB_CallCoinc"
		case "DISTANCE"  : return "XB_CallDistance"
		case "MAGNIFY"   : return "XB_CallMagnify"

		' 3. High-Res & RGB Graphics Extensions (ABASIC / v9938)
		case "GRAPHICS"  : return "XB_CallGraphics"
		case "DCOLOR"    : return "XB_CallDColor"
		case "PALETTE"   : return "XB_CallPalette"
		case "PLOT"      : return "XB_CallPlot"
		case "LINE"      : return "XB_CallLine"
		case "DRAW"      : return "XB_CallDraw"
		case "DRAWTO"    : return "XB_CallDrawTo"
		case "BOX"       : return "XB_CallBox"
		case "CIRCLE"    : return "XB_CallCircle"
		case "FILL"      : return "XB_CallFill"
		case "POINT"     : return "XB_CallPoint"

		' 4. Sound & Speech Synthesis
		case "SOUND"     : return "XB_CallSound"
		case "SAY"       : return "XB_CallSay"
		case "SPEACH"    : return "XB_CallSpeach"

		' 5. Input & Peripherals
		case "KEY"       : return "XB_CallKey"
		case "JOYST"     : return "XB_CallJoyst"
		case "MOUSE"     : return "XB_CallMouse"

		' 6. Filesystem & ABASIC DOS
		case "DIR"       : return "XB_CallDir"
		case "CHDIR"     : return "XB_CallChdir"
		case "CD"        : return "XB_CallChdir"
		case "MKDIR"     : return "XB_CallMkdir"
		case "RMDIR"     : return "XB_CallRmdir"
		case "COPY"      : return "XB_CallCopy"
		case "RENAME"    : return "XB_CallRename"
		case "PROTECT"   : return "XB_CallProtect"
		case "FILES"     : return "XB_CallFiles"

		' 7. TCP/IP Networking
		case "ACCEPT"    : return "XB_CallAccept"

		' 8. System, Clock, Error & Memory Compatibility
		case "TIME"      : return "XB_CallTime"
		case "DATE"      : return "XB_CallDate"
		case "ERR"       : return "XB_CallErr"
		case "VERSION"   : return "XB_CallVersion"
		case "INIT"      : return "XB_CallInit"
		case "POKE"      : return "XB_CallPoke"
		case "PEEK"      : return "XB_CallPeek"

		case else
			if is_user_sub(raw_name) then return "xb_sub_" + raw_name
			return raw_name
	end select
end function

' Rewrites all CALL statements on a line (start-of-line or after THEN/ELSE)
function filter_xb_calls(byval code_line as string) as string
    dim as integer pos_idx = 1, call_start, name_start, name_end, open_paren, close_paren, depth
    dim as string ch, prev_ch, next_ch, call_name, mapped_name, inside_args, full_call
    dim as boolean in_quotes = false, is_spr_color

    do while pos_idx <= len(code_line)
        ch = mid(code_line, pos_idx, 1)

        if ch = chr(34) then
            in_quotes = not in_quotes
            pos_idx += 1
            continue do
        end if

        ' Look for whole-word "CALL " outside of double quotes
        if (not in_quotes) andalso ucase(mid(code_line, pos_idx, 5)) = "CALL " then
            prev_ch = iif(pos_idx > 1, mid(code_line, pos_idx - 1, 1), " ")
            if not is_ident_char(prev_ch) then
                call_start = pos_idx
                name_start = pos_idx + 5
                do while name_start <= len(code_line) andalso mid(code_line, name_start, 1) = " "
                    name_start += 1
                loop

                ' Read the routine name (e.g., CLEAR, COLOR, SPRITE, TALK)
                name_end = name_start
                do while name_end <= len(code_line) andalso is_ident_char(mid(code_line, name_end, 1))
                    name_end += 1
                loop
                call_name = mid(code_line, name_start, name_end - name_start)

                ' Check if arguments follow in (...)
                open_paren = name_end
                do while open_paren <= len(code_line) andalso mid(code_line, open_paren, 1) = " "
                    open_paren += 1
                loop

                if mid(code_line, open_paren, 1) = "(" then
                    ' Find the matching closing ')' accounting for nested parentheses like RPT(" ",8)
                    depth = 1
                    close_paren = open_paren + 1
                    dim as boolean arg_quotes = false
                    do while close_paren <= len(code_line) andalso depth > 0
                        dim as string c2 = mid(code_line, close_paren, 1)
                        if c2 = chr(34) then
                            arg_quotes = not arg_quotes
                        elseif not arg_quotes then
                            if c2 = "(" then depth += 1
                            if c2 = ")" then depth -= 1
                        end if
                        if depth > 0 then close_paren += 1
                    loop

                    inside_args = trim(mid(code_line, open_paren + 1, close_paren - open_paren - 1))

                    ' Skip TI-99/4A assembly-only CALL LOAD(...) and CALL LINK(...)
                    if ucase(call_name) = "LOAD" orelse ucase(call_name) = "LINK" then
                        full_call = "' " + call_name + "(" + inside_args + ")"
                        code_line = left(code_line, call_start - 1) + full_call + mid(code_line, close_paren + 1)
                        pos_idx = call_start + len(full_call)
                        continue do
                    end if

                    ' Detect CALL COLOR(#2, COL) vs CALL COLOR(0, 2, 8)
                    is_spr_color = (ucase(call_name) = "COLOR" andalso left(inside_args, 1) = "#")

                    ' Handle DELSPRITE(ALL) -> XB_CallDelsprite(-1)
                    if ucase(call_name) = "DELSPRITE" andalso ucase(inside_args) = "ALL" then
                        inside_args = "-1"
                    else
                        if ucase(call_name) = "COINC" then
                            dim as integer c_pos = instr(inside_args, ",")
                            if c_pos > 0 andalso ucase(trim(left(inside_args, c_pos - 1))) = "ALL" then
                                inside_args = "-1," + mid(inside_args, c_pos + 1)
                            end if
                        end if

                        ' Strip stray VALIDATE keyword inside CALL args (e.g. detokenizer artifact for #)
                        dim as integer v_pos = 1
                        dim as boolean v_q = false
                        do while v_pos <= len(inside_args)
                            dim as string vc = mid(inside_args, v_pos, 1)
                            if vc = chr(34) then
                                v_q = not v_q
                            elseif (not v_q) andalso ucase(mid(inside_args, v_pos, 8)) = "VALIDATE" then
                                dim as string prev_v = iif(v_pos > 1, mid(inside_args, v_pos - 1, 1), " ")
                                dim as string next_v = iif(v_pos + 8 <= len(inside_args), mid(inside_args, v_pos + 8, 1), " ")
                                if (not is_ident_char(prev_v)) andalso (not is_ident_char(next_v)) then
                                    inside_args = trim(left(inside_args, v_pos - 1) + mid(inside_args, v_pos + 8))
                                    continue do
                                end if
                            end if
                            v_pos += 1
                        loop

                        ' Strip # from sprite numbers outside quotes (#16 -> 16)
                        dim as integer k = 1
                        dim as boolean q2 = false
                        dim as string cleaned_args = ""
                        for k = 1 to len(inside_args)
                            dim as string ck = mid(inside_args, k, 1)
                            if ck = chr(34) then q2 = not q2
                            if ck = "#" andalso (not q2) then
                                ' Skip #
                            else
                                cleaned_args += ck
                            end if
                        next k
                        inside_args = cleaned_args
                    end if

                    mapped_name = map_xb_call_name(call_name, is_spr_color)
                    if ucase(call_name) = "COLOR" andalso (not is_spr_color) then
                        dim as string c_args(30)
                        dim as integer c_cnt = 0, c_d = 0
                        dim as string c_cur = ""
                        for ci as integer = 1 to len(inside_args) + 1
                            dim as string cc = iif(ci <= len(inside_args), mid(inside_args, ci, 1), ",")
                            if cc = "(" then c_d += 1
                            if cc = ")" then c_d -= 1
                            if cc = "," andalso c_d = 0 then
                                c_cnt += 1 : c_args(c_cnt) = trim(c_cur) : c_cur = ""
                            else
                                c_cur += cc
                            end if
                        next ci
                        if c_cnt >= 6 andalso (c_cnt mod 3) = 0 then
                            full_call = ""
                            for ci as integer = 1 to c_cnt step 3
                                if len(full_call) > 0 then full_call += " : "
                                full_call += "XB_CallColor(CInt(" + c_args(ci) + "), CUByte(" + c_args(ci + 1) + "), CUByte(" + c_args(ci + 2) + "))"
                            next ci
                        elseif c_cnt = 4 then
                            full_call = "XB_CallColor(CInt(" + c_args(1) + "), CUByte(" + c_args(2) + "), 1) : " + _
                                        "XB_CallColor(CInt(" + c_args(3) + "), CUByte(" + c_args(4) + "), 1)"
                        elseif c_cnt = 2 then
                            full_call = "XB_CallColor(CInt(" + c_args(1) + "), CUByte(" + c_args(2) + "), 1)"
                        elseif c_cnt = 3 then
                            full_call = "XB_CallColor(CInt(" + c_args(1) + "), CUByte(" + c_args(2) + "), CUByte(" + c_args(3) + "))"
                        else
                            full_call = mapped_name + "(" + inside_args + ")"
                        end if
                    elseif ucase(call_name) = "SPRITE" then
                        dim as string s_args(40)
                        dim as integer s_cnt = 0, s_d = 0
                        dim as string s_cur = ""
                        for si as integer = 1 to len(inside_args) + 1
                            dim as string sc = iif(si <= len(inside_args), mid(inside_args, si, 1), ",")
                            if sc = "(" then s_d += 1
                            if sc = ")" then s_d -= 1
                            if sc = "," andalso s_d = 0 then
                                s_cnt += 1 : s_args(s_cnt) = trim(s_cur) : s_cur = ""
                            else
                                s_cur += sc
                            end if
                        next si
                        if s_cnt = 5 then
                            full_call = "XB_CallSprite(CInt(" + s_args(1) + "), CUByte(" + s_args(2) + "), CUByte(" + s_args(3) + "), CSng(" + s_args(4) + "), CSng(" + s_args(5) + "), 0, 0)"
                        elseif s_cnt = 7 then
                            full_call = "XB_CallSprite(CInt(" + s_args(1) + "), CUByte(" + s_args(2) + "), CUByte(" + s_args(3) + "), CSng(" + s_args(4) + "), CSng(" + s_args(5) + "), CSng(" + s_args(6) + "), CSng(" + s_args(7) + "))"
                        else
                            full_call = mapped_name + "(" + inside_args + ")"
                        end if

                    elseif ucase(call_name) = "PATTERN" then
                        dim as string p_args(20)
                        dim as integer p_cnt = 0, p_d = 0
                        dim as string p_cur = ""
                        for pi as integer = 1 to len(inside_args) + 1
                            dim as string pc = iif(pi <= len(inside_args), mid(inside_args, pi, 1), ",")
                            if pc = "(" then p_d += 1
                            if pc = ")" then p_d -= 1
                            if pc = "," andalso p_d = 0 then
                                p_cnt += 1 : p_args(p_cnt) = trim(p_cur) : p_cur = ""
                            else
                                p_cur += pc
                            end if
                        next pi
                        if p_cnt >= 2 andalso (p_cnt mod 2) = 0 then
                            full_call = ""
                            for pi as integer = 1 to p_cnt step 2
                                if len(full_call) > 0 then full_call += " : "
                                full_call += "XB_CallPattern(CInt(" + p_args(pi) + "), CUByte(" + p_args(pi + 1) + "))"
                            next pi
                        else
                            full_call = mapped_name + "(" + inside_args + ")"
                        end if
                    elseif is_spr_color or ucase(call_name) = "SPRITECOLOR" then
                        dim as integer sc_c = instr(inside_args, ",")
                        if sc_c > 0 then
                            full_call = "XB_CallSpriteColor(CInt(" + trim(left(inside_args, sc_c - 1)) + "), CUByte(" + trim(mid(inside_args, sc_c + 1)) + "))"
                        else
                            full_call = mapped_name + "(" + inside_args + ")"
                        end if
                    else
                        full_call = mapped_name + "(" + inside_args + ")"
                    end if

                    code_line = left(code_line, call_start - 1) + full_call + mid(code_line, close_paren + 1)
                    pos_idx = call_start + len(full_call)
                    continue do
                else
                    ' Zero-argument CALLs in TI XB (e.g. CALL LOAD::CALL LINK::CALL LOCATE) are !@P- prescan declarations
                    if ucase(call_name) = "CLEAR" then
                        full_call = "XB_CallClear()"
                    elseif is_user_sub(call_name) then
                        full_call = call_name + "()"
                    else
                        full_call = "' prescan CALL " + call_name
                    end if
                    code_line = left(code_line, call_start - 1) + full_call + mid(code_line, name_end)
                    pos_idx = call_start + len(full_call)
                    continue do
                end if
            end if
        end if

        pos_idx += 1
    loop

    return code_line
end function

function is_already_dimmed(byval ident_name as string) as boolean
    dim as integer i
    dim as string target = lcase(ident_name)
    dim as string entry
    for i = 1 to my_dim_counter
        entry = lcase(trim(my_dim_variables(i)))
        ' Matches "dim as double A", "dim shared as string xb_string_A", or "dim WI(9) as double"
        if right(entry, len(target) + 1) = " " + target then return true
        if instr(entry, " " + target + "(") > 0 then return true
    next i
    return false
end function

function is_keyword_or_func(byval ident_name as string) as boolean
    dim as string u = ucase(ident_name)
    ' Skip anything already prefixed by our transpiler (xb_string_*, XB_Call*, xb_err)

	if left(u, 3) = "XB_" andalso left(u, 7) <> "XB_NUM_" andalso left(u, 6) <> "XB_TI_" then return true
 	if left(u, 2) = "FN" andalso len(u) >= 3 then return true

        dim as string kw = "|ABS|ACCEPT|ACOS|ALL|AND|AS|ASC|ASIN|AT|ATN|BEEP|BIN|BYREF|BYVAL|" + _
                       "CALL|CASE|CBYTE|CDBL|CHR|CINT|CLNG|CLNGINT|CLOSE|CLS|COLOR|" + _
                       "COMMAND|CON|CONST|COS|CSNG|CSRLIN|CUBYTE|CUINT|CULNG|CULNGINT|" + _
                       "CUSHORT|DATA|DATE|DEC|DECLARE|DEF|DELETE|DIGIT|DIM|DISPLAY|DO|DOUBLE|ELSE|" + _
                       "ELSEIF|END|ENVIRON|EOF|EQV|ERASE|ERR|ERROR|ESP|EXIT|EXP|FALSE|FIX|" + _
                       "BREAK|ESC|FOR|FORK|GOTO|GOSUB|IF|" + _
                       "INLINE|INPUT|INSTR|INSTRI|INSTRREV|INT|IS|LBOUND|LCASE|" + _
                       "LCLIP|LEFT|LEN|LET|LINE|LJUST|LOC|LOCATE|LOF|LOG|LOOP|LSET|" + _
                       "LTRIM|MAT|MAX|MID|MIN|MKB|MKD|MKI|MKL|MKQ|MKS|MOD|NEXT|NOT|NULL|" + _
                       "NUMERIC|OCT|OCTO|ON|OPEN|OR|OUT|OUTPUT|PEEK|PI|POKE|POS|PRESERVE|" + _
                       "PRINT|RANDOMIZE|RCLIP|READ|REDIM|REM|RESTORE|RETURN|RIGHT|RINSTR|RINSTRI|" + _
                       "RJUST|RND|ROTL|ROTR|RSET|RSP|RTRIM|RUN|SBYTE|SEEK|SEG|SELECT|SGN|" + _
                       "SHARED|SHELL|SHL|SHR|SIN|SINGLE|SIZE|SLEEP|SLONG|SPACE|SPC|" + _
                       "SQR|SSHORT|STATIC|STEP|STOP|STR|STRING|STUFF|SUB|SUBEND|SUBEXIT|" + _
                       "SWAP|TAB|TALK|TAN|THEN|TIME|TIMER|TO|TRIM|TRN|TRUE|UALPHA|UBOUND|" + _
                       "UBYTE|UCASE|UINTEGER|ULONG|UNTIL|USHORT|USING|VAL|VALIDATE|VERSION|" + _
                       "WEND|WHILE|WRITE|XLONG|XOR|ZER|"

    return instr(kw, "|" + u + "|") > 0
end function

sub collect_double_variables(byval code_line as string)
    dim as integer pos_idx = 1, start_pos
    dim as string ch, ident_name, next_ch
    dim as boolean in_quotes = false

    ' Ignore comment lines or SUB declarations
    dim as string trimmed = ucase(ltrim(code_line))
    if left(trimmed, 1) = "'" orelse left(trimmed, 4) = "REM " orelse left(trimmed, 4) = "SUB " then
        exit sub
    end if

    do while pos_idx <= len(code_line)
        ch = mid(code_line, pos_idx, 1)

        if ch = chr(34) then
            in_quotes = not in_quotes
            pos_idx += 1
            continue do
        end if

        if (ch = "'") andalso (not in_quotes) then exit do
		
	    ' Found start of an identifier (A-Z or _)

		dim as integer code_val = asc(ucase(ch))
		if (not in_quotes) andalso cbool((code_val >= 65 and code_val <= 90) or (code_val = 95)) then

            start_pos = pos_idx
            do while pos_idx <= len(code_line) andalso is_ident_char(mid(code_line, pos_idx, 1))
                pos_idx += 1
            loop

            ident_name = mid(code_line, start_pos, pos_idx - start_pos)
            if lcase(ident_name) = "_mi" orelse lcase(ident_name) = "_mj" orelse _
               lcase(ident_name) = "xbcursorrow" orelse lcase(ident_name) = "xbcursorcol" then continue do
            
            if ucase(left(trimmed, 5)) = "OPEN " orelse ucase(left(trimmed, 6)) = "RESET " orelse ucase(left(trimmed, 6)) = "ERASE " then continue do
            
            next_ch = mid(ltrim(mid(code_line, pos_idx)), 1, 1)
			
            ' Skip if followed by '(' (array or function) or ':' (label)
	        ' Skip if followed by '(' (array or function) or ':' (label)
	        if (next_ch <> "(") andalso (next_ch <> ":") then
                if (not is_keyword_or_func(ident_name)) andalso (not is_already_dimmed(ident_name)) then
                    my_dim_counter += 1
                    if left(ident_name, 7) = "xb_int_" then
                        my_dim_variables(my_dim_counter) = "dim shared as integer " + ident_name
                    else
                        my_dim_variables(my_dim_counter) = "dim shared as double " + ident_name
                    end if
                end if
            end if
        else
            pos_idx += 1
        end if
    loop
end sub

function filter_display_accept(byval code_line as string) as string
    dim as string res = code_line
    dim as integer pos_idx = 1
    dim as boolean in_quotes = false

    ' 1. Convert TI XB '&' string concatenation outside quotes to '+'
    do while pos_idx <= len(res)
        dim as string ch = mid(res, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif (not in_quotes) andalso ch = "&" then
            mid(res, pos_idx, 1) = "+"
        end if
        pos_idx += 1
    loop

    ' 2. Rewrite ALL DISPLAY AT(r,c) [ERASE ALL] [BEEP] [SIZE(n)]: [USING fmt:] expr1; expr2 -> XB_DisplayAt(r, c, expr, n)
    dim as integer open_p = 0
    dim as integer d_pos = find_kw_paren(res, "DISPLAY AT", open_p)
    do while d_pos > 0
        dim as string prefix = left(res, d_pos - 1)
        dim as string rest = mid(res, open_p + 1)
        dim as string coords = ""

        ' Find matching ')' for AT(...) accounting for nested parens like LEN(x)/2
        dim as integer depth = 1, p_close = 1
        do while p_close <= len(rest) andalso depth > 0
            if mid(rest, p_close, 1) = "(" then depth += 1
            if mid(rest, p_close, 1) = ")" then depth -= 1
            if depth > 0 then p_close += 1
        loop
        coords = trim(left(rest, p_close - 1))
        if right(coords, 1) = "," then coords = coords + "1"

        rest = ltrim(mid(rest, p_close + 1))

        dim as string sz_arg = "0"
        dim as integer opt_p = 1, opt_depth = 0, colon_p = 0
        dim as boolean opt_q = false
        do while opt_p <= len(rest)
            dim as string oc = mid(rest, opt_p, 1)
            if oc = chr(34) then
                opt_q = not opt_q
            elseif not opt_q then
                if oc = "(" then opt_depth += 1
                if oc = ")" then opt_depth -= 1
                if oc = ":" andalso opt_depth = 0 then
                    colon_p = opt_p
                    exit do
                end if
            end if
            opt_p += 1
        loop

        if colon_p > 0 then
            dim as string opts = ucase(trim(left(rest, colon_p - 1)))
            dim as integer sz_idx = instr(opts, "SIZE")
            if sz_idx > 0 then
                dim as integer sp1 = instr(sz_idx + 4, opts, "(")
                dim as integer sp2 = instr(sp1 + 1, opts, ")")
                if sp1 > 0 andalso sp2 > sp1 then
                    sz_arg = trim(mid(opts, sp1 + 1, sp2 - sp1 - 1))
                end if
            end if
            rest = mid(rest, colon_p)
        end if

        if left(rest, 1) = ":" then
            dim as string body = trim(mid(rest, 2))
            if ucase(left(body, 6)) = "USING " then
                dim as integer u_col = instr(7, body, ":")
                if u_col > 0 then body = trim(mid(body, u_col + 1))
            end if

            dim as string suffix = ""
            dim as integer scan_i = 1, next_stmt = 0, s_depth = 0
            dim as boolean scan_q = false
            do while scan_i <= len(body)
                dim as string sc = mid(body, scan_i, 1)
                if sc = chr(34) then
                    scan_q = not scan_q
                elseif not scan_q then
                    if sc = "(" then s_depth += 1
                    if sc = ")" then s_depth -= 1
                    if s_depth = 0 then
                        if sc = ":" then
                            next_stmt = scan_i
                            exit do
                        elseif ucase(mid(body, scan_i, 6)) = " ELSE " then
                            next_stmt = scan_i
                            exit do
                        end if
                    end if
                end if
                scan_i += 1
            loop
            if next_stmt > 0 then
                suffix = mid(body, next_stmt)
                body = trim(left(body, next_stmt - 1))
            end if

            dim as integer k = 1
            dim as boolean q = false
            dim as string expr = "", part = "", q_str = chr(34) + chr(34)
            do while k <= len(body)
                dim as string ck = mid(body, k, 1)
                if ck = chr(34) then
                    q = not q
                    part += ck
                elseif (not q) andalso ck = ";" then
                    if len(trim(part)) > 0 then
                        if len(expr) > 0 then expr += " + "
                        expr += "XB_Str(" + trim(part) + ")"
                        part = ""
                    end if
                elseif (not q) andalso ucase(mid(body, k, 4)) = "TAB(" then
                    dim as integer t_end = instr(k, body, ")")
                    if t_end > k then
                        part += chr(34) + "   " + chr(34)
                        k = t_end
                    end if
                else
                    part += ck
                end if
                k += 1
            loop
            if len(trim(part)) > 0 then
                if len(expr) > 0 then expr += " + "
                expr += "XB_Str(" + trim(part) + ")"
            end if
            if len(trim(expr)) = 0 then expr = q_str

            res = prefix + "XB_DisplayAt(" + coords + ", " + expr + ", " + sz_arg + ")" + suffix
        else
            res = prefix + "XB_DisplayAt(" + coords + ", " + chr(34) + chr(34) + ")"
        end if

        d_pos = find_kw_paren(res, "DISPLAY AT", open_p)
    loop

    ' 3. Rewrite ACCEPT AT(r,c) [VALIDATE(...)] [SIZE(n)]: var -> XB_AcceptAt(r, c, var, val, sz)
        ' 3. Rewrite ACCEPT AT(r,c) [VALIDATE(...)] [SIZE(n)]: var -> XB_AcceptAt(r, c, var, val, sz)
    dim as integer a_pos = find_kw_paren(res, "ACCEPT AT", open_p)
    if a_pos > 0 then
        dim as string prefix = left(res, a_pos - 1)
        dim as string rest = mid(res, open_p + 1)
        dim as integer p_close = instr(rest, ")")
        dim as string coords = left(rest, p_close - 1)
        rest = ltrim(mid(rest, p_close + 1))

        dim as string q_empty = chr(34) + chr(34)
        dim as string val_arg = q_empty
        dim as string sz_arg = "0"
        dim as string beep_prefix = ""

        do while len(rest) > 0 andalso left(rest, 1) <> ":"
            if ucase(left(rest, 4)) = "BEEP" then
                beep_prefix = "XB_CallSound(100, 1397, 2) : "
                rest = ltrim(mid(rest, 5))
            elseif ucase(left(rest, 5)) = "ERASE" then
                rest = ltrim(mid(rest, 6))
            elseif ucase(left(rest, 8)) = "VALIDATE" andalso left(ltrim(mid(rest, 9)), 1) = "(" then
                dim as integer v_open = instr(rest, "(")
                dim as integer v_close = instr(v_open + 1, rest, ")")
                dim as string v_inner = ucase(trim(mid(rest, v_open + 1, v_close - v_open - 1)))
                if left(v_inner, 1) = chr(34) then
                    val_arg = trim(mid(rest, v_open + 1, v_close - v_open - 1))
                elseif v_inner = "DIGIT" orelse v_inner = "NUMERIC" then
                    val_arg = chr(34) + "0123456789" + chr(34)
                else
                    val_arg = chr(34) + "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789=/,. " + chr(34)
                end if
                rest = ltrim(mid(rest, v_close + 1))
            elseif ucase(left(rest, 4)) = "SIZE" andalso left(ltrim(mid(rest, 5)), 1) = "(" then
                dim as integer s_open = instr(rest, "(")
                dim as integer s_close = instr(s_open + 1, rest, ")")
                sz_arg = trim(mid(rest, s_open + 1, s_close - s_open - 1))
                rest = ltrim(mid(rest, s_close + 1))
            else
                exit do
            end if
        loop

        if left(rest, 1) = ":" then
            dim as string target_var = trim(mid(rest, 2))
            res = prefix + beep_prefix + "XB_AcceptAt(" + coords + ", " + target_var + ", " + val_arg + ", " + sz_arg + ")"
        end if
    end if


    return res
end function

function filter_print(byval code_line as string) as string
    dim as string trimmed = trim(code_line)
    dim as string u = ucase(trimmed)

    ' Rewrite single-line IF ... THEN PRINT ... / ELSE PRINT ... -> XB_Print(...)
    if left(u, 3) = "IF " then
        dim as integer p_idx = 4
        dim as boolean in_q_if = false
        do while p_idx <= len(trimmed)
            dim as string ch = mid(trimmed, p_idx, 1)
            if ch = chr(34) then
                in_q_if = not in_q_if
            elseif not in_q_if then
   				if ucase(mid(trimmed, p_idx, 6)) = " THEN " orelse ucase(mid(trimmed, p_idx, 6)) = " ELSE " then
                    dim as string after_kw = ltrim(mid(trimmed, p_idx + 6))
                    if ucase(left(after_kw, 6)) = "PRINT " orelse ucase(after_kw) = "PRINT" orelse _
                       ucase(left(after_kw, 7)) = "LPRINT " orelse ucase(after_kw) = "LPRINT" then
                        dim as integer c_pos = 0, d_p = 0
                        dim as boolean q_p = false
                        for j as integer = 1 to len(after_kw)
                            dim as string cj = mid(after_kw, j, 1)
                            if cj = chr(34) then
                                q_p = not q_p
                            elseif not q_p then
                                if cj = "(" then d_p += 1
                                if cj = ")" then d_p -= 1
                                if cj = ":" andalso d_p = 0 then c_pos = j : exit for
                                if ucase(mid(after_kw, j, 6)) = " ELSE " andalso d_p = 0 then c_pos = j + 1 : exit for
                            end if
                        next j
                        dim as string print_part = iif(c_pos > 0, trim(left(after_kw, c_pos - 1)), after_kw)
                        dim as string tail_part  = iif(c_pos > 0, " " + mid(after_kw, c_pos), "")
                        dim as string converted  = filter_print(print_part)
                        trimmed = left(trimmed, p_idx + 5) + converted + tail_part
                        u = ucase(trimmed)
                        p_idx += 5 + len(converted)
                        continue do
                    end if
                end if
            end if
            p_idx += 1
        loop
        return trimmed
    end if

    dim as string fn_name = "XB_Print"
    dim as integer kw_len = 5

    if u = "LPRINT" orelse left(u, 7) = "LPRINT " then
        fn_name = "XB_LPrint"
        kw_len = 6
    elseif u <> "PRINT" andalso left(u, 6) <> "PRINT " then
        return code_line
    end if

    if len(u) = kw_len then return fn_name + "("""", True)"

    dim as string body = trim(mid(trimmed, kw_len + 2))
    ' Let PRINT #n: pass through untouched if handled elsewhere
    if left(body, 1) = "#" then return code_line

    dim as string out_calls = "", built_expr = "", cur_item = ""
    dim as integer i = 1, depth = 0
    dim as boolean in_q = false

    do while i <= len(body)
        dim as string ch = mid(body, i, 1)
        if ch = chr(34) then
            in_q = not in_q
            cur_item += ch
        elseif not in_q then
            if ch = "(" then
                depth += 1
                cur_item += ch
            elseif ch = ")" then
                depth -= 1
                cur_item += ch
            elseif ch = ":" andalso depth = 0 then
                if len(trim(cur_item)) > 0 then
                    if len(built_expr) > 0 then built_expr += " + "
                    built_expr += "XB_Str(" + trim(cur_item) + ")"
                    cur_item = ""
                end if
                if len(built_expr) > 0 then
                    out_calls += fn_name + "(" + built_expr + ", True) : "
                    built_expr = ""
                else
                    out_calls += fn_name + "("""", True) : "
                end if
            elseif (ch = ";" orelse ch = "," orelse ch = "&") andalso depth = 0 then
                ' Keep &H, &O, &B numeric literals intact
                if ch = "&" andalso i < len(body) then
                    dim as string nxt = ucase(mid(body, i + 1, 1))
                    if nxt = "H" orelse nxt = "O" orelse nxt = "B" then
                        cur_item += ch
                        i += 1
                        continue do
                    end if
                end if

                if len(trim(cur_item)) > 0 then
                    dim as string wrapped = "XB_Str(" + trim(cur_item) + ")"
                    if len(built_expr) > 0 then built_expr += " + "
                    built_expr += wrapped
                    cur_item = ""
                end if
                if ch = "," then
                    if len(built_expr) > 0 then
                        out_calls += fn_name + "(" + built_expr + ", False) : "
                        built_expr = ""
                    end if
                    out_calls += "XB_PrintComma() : "
                end if
            elseif ucase(mid(body, i, 4)) = "TAB(" then
                dim as integer depth_t = 1, p_end = i + 4
                do while p_end <= len(body) andalso depth_t > 0
                    if mid(body, p_end, 1) = "(" then depth_t += 1
                    if mid(body, p_end, 1) = ")" then depth_t -= 1
                    if depth_t > 0 then p_end += 1
                loop
                if p_end <= len(body) then
                    dim as string t_val = mid(body, i + 4, p_end - i - 4)
                    if len(trim(cur_item)) > 0 then
                        if len(built_expr) > 0 then built_expr += " + "
                        built_expr += "XB_Str(" + trim(cur_item) + ")"
                        cur_item = ""
                    end if
                    if len(built_expr) > 0 then
                        out_calls += fn_name + "(" + built_expr + ", False) : "
                        built_expr = ""
                    end if
                    out_calls += fn_name + "(XB_Tab(" + t_val + "), False) : "
                    i = p_end
                end if
            
            else
                cur_item += ch
            end if
        else
            cur_item += ch
        end if
        i += 1
    loop

    dim as boolean trailing_sep = (right(trim(body), 1) = ";" orelse right(trim(body), 1) = ",")
    if len(trim(cur_item)) > 0 then
        if len(built_expr) > 0 then built_expr += " + "
        built_expr += "XB_Str(" + trim(cur_item) + ")"
    end if

    if len(built_expr) > 0 then
        out_calls += fn_name + "(" + built_expr + ", " + iif(trailing_sep, "False", "True") + ")"
    elseif right(out_calls, 3) = " : " then
        out_calls = left(out_calls, len(out_calls) - 3)
    end if

    return out_calls
end function

function filter_reserved_num_vars(byval code_line as string) as string
    dim as string res = code_line
    dim as integer pos_idx = 1, start_pos
    dim as boolean in_quotes = false

   dim as string reserved = "|LEFT|RIGHT|MID|STR|CHR|LEN|VAL|INT|ABS|SGN|SQR|SIN|COS|TAN|ATN|EXP|LOG|" + _
                         "DIR|CURDIR|FREEFILE|TIMER|SCREEN|WIDTH|POINT|CIRCLE|PAINT|DRAW|" + _
                         "BASE|OPTION|TYPE|UNION|ENUM|POINTER|PTR|SCOPE|NAMESPACE|" + _
                         "AL|AH|AX|BL|BH|BX|CL|CH|CX|DL|DH|DX|SI|DI|SP|BP|CS|DS|ES|FS|GS|SS|IP|ST|" + _
                         "CO|FB|GE|LINE|LT|ERF|VAR|RSP|ESP|"
                         
    do while pos_idx <= len(res)
        dim as string ch = mid(res, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
            pos_idx += 1
            continue do
        end if
		if (not in_quotes) andalso is_ident_char(ch) andalso cbool(asc(ch) < 48 or asc(ch) > 57) then

            start_pos = pos_idx
            do while pos_idx <= len(res) andalso is_ident_char(mid(res, pos_idx, 1))
                pos_idx += 1
            loop
            dim as string ident = mid(res, start_pos, pos_idx - start_pos)
            dim as string next_c = mid(ltrim(mid(res, pos_idx)), 1, 1)
            ' If a reserved function name is NOT followed by '(', it is being used as a numeric variable!
            if next_c <> "(" andalso instr(reserved, "|" + ucase(ident) + "|") > 0 then
                dim as string safe_name = "xb_num_" + ident
                res = left(res, start_pos - 1) + safe_name + mid(res, pos_idx)
                pos_idx = start_pos + len(safe_name)
                continue do
            end if
        else
            pos_idx += 1
        end if
    loop
    return res
end function

function filter_file_io(byval code_line as string) as string
    dim as string t = trim(code_line), u = ucase(t)

    if left(u, 7) = "DELETE " then return "XB_Delete(" + trim(mid(t, 8)) + ")"

    if left(u, 6) = "CLOSE " then
        dim as string ch = trim(mid(t, 7))
        if left(ch, 1) = "#" then ch = trim(mid(ch, 2))
        return "XB_Close(" + ch + ")"
    end if

    if left(u, 6) = "ERASE " andalso left(trim(mid(t, 7)), 1) = "#" then
        return "' X3.113 ERASE handled on open/reset"
    end if

    if left(u, 6) = "RESET " andalso left(trim(mid(t, 7)), 1) = "#" then
        dim as string rest = trim(mid(trim(mid(t, 7)), 2))
        dim as integer cPos = instr(rest, ":")
        dim as string chStr = iif(cPos > 0, trim(left(rest, cPos - 1)), rest)
        dim as integer chIdx = val(chStr)
        if chIdx >= 1 andalso chIdx <= 64 andalso len(x3113_chan_file(chIdx)) > 0 then
            return "XB_Close(" + chStr + ") : XB_Open(" + chStr + ", " + x3113_chan_file(chIdx) + ", ""INPUT"")"
        end if
        return "' X3.113 RESET #" + chStr
    end if

    if left(u, 5) = "OPEN " then
        dim as string rest = trim(mid(t, 6))
        if left(rest, 1) = "#" then rest = trim(mid(rest, 2))
        dim as integer cPos = instr(rest, ":")
        if cPos > 0 then
            dim as string chStr = trim(left(rest, cPos - 1))
            dim as string spec = trim(mid(rest, cPos + 1))
            if ucase(left(spec, 5)) = "NAME " then
                dim as string afterName = trim(mid(spec, 6))
                dim as integer commaPos = instr(afterName, ",")
                dim as string fExpr = iif(commaPos > 0, trim(left(afterName, commaPos - 1)), afterName)
                dim as string uSpec = ucase(afterName)
                dim as string modeStr = "OUTPUT"
                if instr(uSpec, "ACCESS INPUT") > 0 then modeStr = "INPUT"
                dim as integer chIdx = val(chStr)
                if chIdx >= 1 andalso chIdx <= 64 then x3113_chan_file(chIdx) = fExpr
                return "XB_Open(" + chStr + ", " + fExpr + ", " + chr(34) + modeStr + chr(34) + ")"
            end if
            dim as integer commaPos = instr(spec, ",")
            if commaPos > 0 then
                return "XB_Open(" + chStr + ", " + trim(left(spec, commaPos - 1)) + ", " + chr(34) + trim(mid(spec, commaPos + 1)) + chr(34) + ")"
            end if
            return "XB_Open(" + chStr + ", " + spec + ", """")"
        end if
    end if

   if left(u, 6) = "PRINT " andalso left(trim(mid(t, 7)), 1) = "#" then
        dim as string rest = trim(mid(trim(mid(t, 7)), 2))
        dim as integer cPos = instr(rest, ":")
        if cPos > 0 then
            dim as string chPart = trim(left(rest, cPos - 1))
            dim as string seekPrefix = ""
            dim as integer recPos = instr(ucase(chPart), "REC ")
            if recPos > 0 then
                dim as integer commaP = instr(chPart, ",")
                dim as string realCh = trim(left(chPart, commaP - 1))
                dim as string recExpr = trim(mid(chPart, recPos + 4))
                seekPrefix = "XB_SeekRec(" + realCh + ", " + recExpr + ") : "
                chPart = realCh
            end if
            dim as string body = trim(mid(rest, cPos + 1))
            dim as boolean semi = (right(body, 1) = ";")
            if semi then body = trim(left(body, len(body) - 1))
            if len(body) = 0 then return seekPrefix + "XB_PrintFile(" + chPart + ", """", True)"
            return seekPrefix + "XB_PrintFile(" + chPart + ", " + BuildPrintExpr(body) + ", " + iif(semi, "False", "True") + ")"
        else
            if instr(ucase(rest),"REC ")>0 then
 dim as integer cp=instr(rest,","),rp=instr(ucase(rest),"REC ")
 return "XB_SeekRec("+trim(left(rest,cp-1))+", "+trim(mid(rest,rp+4))+") : XB_PrintFile("+trim(left(rest,cp-1))+", """", True)"
 end if
 return "XB_PrintFile(" + rest + ", """", True)"
        end if
    end if

    if (left(u, 7) = "LINPUT " orelse left(u, 11) = "LINE INPUT ") then
        dim as integer kwOff = iif(left(u, 11) = "LINE INPUT ", 12, 8)
        if left(trim(mid(t, kwOff)), 1) = "#" then
            dim as string rest = trim(mid(trim(mid(t, kwOff)), 2))
            dim as integer cPos = instr(rest, ":")
            if cPos > 0 then return "XB_LInputFile(" + trim(left(rest, cPos - 1)) + ", " + trim(mid(rest, cPos + 1)) + ")"
        end if
    end if

    if left(u, 6) = "INPUT " andalso left(trim(mid(t, 7)), 1) = "#" then
        dim as string rest = trim(mid(trim(mid(t, 7)), 2))
        dim as integer cPos = instr(rest, ":")
        if cPos > 0 then
            dim as string chPart = trim(left(rest, cPos - 1))
            dim as string seekPrefix = ""
            dim as integer recPos = instr(ucase(chPart), "REC ")
            if recPos > 0 then
                dim as integer commaP = instr(chPart, ",")
                dim as string realCh = trim(left(chPart, commaP - 1))
                dim as string recExpr = trim(mid(chPart, recPos + 4))
                seekPrefix = "XB_SeekRec(" + realCh + ", " + recExpr + ") : "
                chPart = realCh
            end if
            dim as string vList = trim(mid(rest, cPos + 1))
            dim as string out_in = "", cur_v = ""
            dim as integer d_v = 0
            for vi as integer = 1 to len(vList) + 1
                dim as string vc = iif(vi <= len(vList), mid(vList, vi, 1), ",")
                if vc = "(" then d_v += 1
                if vc = ")" then d_v -= 1
                if vc = "," andalso d_v = 0 then
                    cur_v = trim(cur_v)
                    if len(cur_v) > 0 then
                        if len(out_in) > 0 then out_in += " : "
                        if left(cur_v, 10) = "xb_string_" then
                            out_in += "XB_InputFileStr(" + chPart + ", " + cur_v + ")"
                        else
                            out_in += "XB_InputFileNum(" + chPart + ", " + cur_v + ")"
                        end if
                    end if
                    cur_v = ""
                else
                    cur_v += vc
                end if
            next vi
            if len(out_in) > 0 then return seekPrefix + out_in
        end if
    end if

    dim as integer ePos = instr(u, "EOF(")
    if ePos > 0 then t = left(t, ePos - 1) + "XB_Eof(" + mid(t, ePos + 4)

    return t
end function

function filter_console_input(byval code_line as string) as string
    dim as string t = trim(code_line), u = ucase(t)
    dim as integer kw_len = 0

    if left(u, 6) = "INPUT " then
        kw_len = 6
    elseif left(u, 7) = "LINPUT " then
        kw_len = 7
    else
        return code_line
    end if

    dim as string rest = trim(mid(t, kw_len + 1))
    if left(rest, 1) = "#" then return code_line

    dim as string promptStr = chr(34) + "? " + chr(34)
    dim as string varList = rest

    if left(rest, 1) = chr(34) then
        dim as integer qEnd = instr(2, rest, chr(34))
        if qEnd > 1 then
            promptStr = left(rest, qEnd)
            dim as string afterPrompt = ltrim(mid(rest, qEnd + 1))
            if left(afterPrompt, 1) = ":" orelse left(afterPrompt, 1) = ";" orelse left(afterPrompt, 1) = "," then
                varList = trim(mid(afterPrompt, 2))
            end if
        end if
    end if

    if kw_len = 7 then
        return trim(varList) + " = XB_ReadRawInputLine(" + promptStr + ")"
    end if

    dim as string vars(64)
    dim as integer var_count = 0
    dim as string cur_var = ""
    dim as integer k = 1, depth = 0
    for k = 1 to len(varList) + 1
        dim as string ch = iif(k <= len(varList), mid(varList, k, 1), ",")
        if ch = "(" then depth += 1
        if ch = ")" then depth -= 1
        if ch = "," andalso depth = 0 then
            cur_var = trim(cur_var)
            if len(cur_var) > 0 then
                var_count += 1
                vars(var_count) = cur_var
            end if
            cur_var = ""
        else
            cur_var += ch
        end if
    next k

    if var_count = 0 then return code_line

    dim as string typeMask = ""
    for k = 1 to var_count
        if left(vars(k), 10) = "xb_string_" then
            typeMask += "S"
        else
            typeMask += "N"
        end if
    next k

    dim as string out_code = "XB_InputAnsi(" + promptStr + ", " + chr(34) + typeMask + chr(34) + ")"
    for k = 1 to var_count
        if left(vars(k), 10) = "xb_string_" then
            out_code += " : " + vars(k) + " = XB_InputGetStr(" + str(k) + ")"
        else
            out_code += " : " + vars(k) + " = XB_InputGetNum(" + str(k) + ")"
        end if
    next k

    return out_code
end function

function filter_def_fn(byval code_line as string) as string
    dim as string trimmed = trim(code_line)
    if ucase(left(trimmed, 4)) <> "DEF " then return ""

    dim as string rest = trim(mid(trimmed, 5))
    dim as integer eq_pos = instr(rest, "=")
    if eq_pos = 0 then return ""

    dim as string sig = trim(left(rest, eq_pos - 1))
    dim as string expr = trim(mid(rest, eq_pos + 1))
    dim as string ret_type = iif(instr(sig, "$") > 0, " As String", " As Double")

    ' Run variable prefixing on both signature and expression
    sig = filter_variables(sig)
    expr = filter_variables(expr)

    ' Add ByVal to each parameter inside (...)
    dim as integer p1 = instr(sig, "(")
    dim as integer p2 = instr(sig, ")")
    if p1 > 0 andalso p2 > p1 + 1 then
        dim as string raw_params = trim(mid(sig, p1 + 1, p2 - p1 - 1))
        dim as string typed_params = "", part = ""
        dim as integer k = 1
        for k = 1 to len(raw_params) + 1
            dim as string ch = iif(k <= len(raw_params), mid(raw_params, k, 1), ",")
            if ch = "," then
                part = trim(part)
                if len(part) > 0 then
                    if len(typed_params) > 0 then typed_params += ", "
                    dim as string p_type = iif(left(part, 10) = "xb_string_", " As String", iif(left(part, 7) = "xb_int_", " As Integer", " As Double"))
                    typed_params += "ByVal " + part + p_type
                end if
                part = ""
            else
                part += ch
            end if
        next k
        sig = left(sig, p1) + typed_params + ")"
    end if

    return "Function " + sig + ret_type + !"\n    Return " + expr + !"\nEnd Function\n"
end function

function expand_single_multi_assign(byval stmt_in as string) as string
    dim as string trimmed = trim(stmt_in)
    dim as string u = ucase(trimmed)
    if left(trimmed, 1) = "'" orelse left(u, 4) = "REM " orelse left(u, 4) = "DIM " then
        return stmt_in
    end if

    ' If this chunk has THEN or ELSE, only expand the part after THEN / ELSE
    dim as integer prefix_end = 0, p = 1
    dim as boolean q = false
    do while p <= len(trimmed)
        if mid(trimmed, p, 1) = chr(34) then
            q = not q
        elseif not q then
            if ucase(mid(trimmed, p, 6)) = " THEN " orelse ucase(mid(trimmed, p, 6)) = " ELSE " then
                prefix_end = p + 5
            end if
        end if
        p += 1
    loop

    dim as string prefix = iif(prefix_end > 0, left(trimmed, prefix_end) + " ", "")
    dim as string body = iif(prefix_end > 0, trim(mid(trimmed, prefix_end + 1)), trimmed)
    if ucase(left(body, 4)) = "FOR " then return stmt_in

    dim as integer pos_idx = 1, depth = 0, eq_pos = 0
    dim as boolean in_quotes = false
    do while pos_idx <= len(body)
        dim as string ch = mid(body, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif not in_quotes then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if ch = "=" andalso depth = 0 then eq_pos = pos_idx : exit do
        end if
        pos_idx += 1
    loop

    if eq_pos <= 1 then return stmt_in
    dim as string lhs = trim(left(body, eq_pos - 1))
    dim as string rhs = trim(mid(body, eq_pos + 1))
    if instr(lhs, ",") = 0 then return stmt_in

    dim as string vars(20), result_str = ""
    dim as integer var_count = 0, start_idx = 1
    depth = 0 : in_quotes = false
    for pos_idx = 1 to len(lhs)
        dim as string ch = mid(lhs, pos_idx, 1)
        if ch = chr(34) then
            in_quotes = not in_quotes
        elseif not in_quotes then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if ch = "," andalso depth = 0 then
                var_count += 1
                vars(var_count) = trim(mid(lhs, start_idx, pos_idx - start_idx))
                start_idx = pos_idx + 1
            end if
        end if
    next pos_idx
    var_count += 1
    vars(var_count) = trim(mid(lhs, start_idx))

    for pos_idx = 1 to var_count
        if len(vars(pos_idx)) > 0 then
            if len(result_str) > 0 then result_str += " : "
            result_str += vars(pos_idx) + " = " + rhs
        end if
    next pos_idx

    return prefix + result_str
end function

function filter_multi_assign(byval code_line as string) as string
    dim as string trimmed = trim(code_line)
    if left(trimmed, 1) = "'" orelse ucase(left(trimmed, 4)) = "REM " then
        return code_line
    end if

    dim as string out_str = "", part = ""
    dim as integer depth = 0
    dim as boolean in_q = false

    for i as integer = 1 to len(trimmed) + 1
        dim as string ch = iif(i <= len(trimmed), mid(trimmed, i, 1), ":")
        if ch = chr(34) then
            in_q = not in_q
            part += ch
        elseif not in_q then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if ch = ":" andalso depth = 0 then
                if len(out_str) > 0 then out_str += " : "
                out_str += expand_single_multi_assign(part)
                part = ""
            else
                part += ch
            end if
        else
            part += ch
        end if
    next i

    return iif(len(out_str) > 0, out_str, code_line)
end function

function strip_inline_bang(byval s as string) as string
    dim as integer i = 1
    dim as boolean in_q = false
    do while i <= len(s)
        dim as string ch = mid(s, i, 1)
        if ch = chr(34) then
            in_q = not in_q
		elseif (not in_q) andalso cbool(ch = "!" orelse ch = "'") then
            return trim(left(s, i - 1))
        end if
        i += 1
    loop
    return trim(s)
end function

function replace_tabs(byval s as string) as string
    dim as string res = ""
    for i as integer = 1 to len(s)
        dim as integer c = asc(mid(s, i, 1))
        if c = 9 then
            res += " "
        elseif c >= 32 then
            res += mid(s, i, 1)
        end if
    next i
    return res
end function

Function BuildPrintExpr(ByVal body As String) As String
    Dim As Integer k = 1, p_depth = 0
    Dim As Boolean q = False
    Dim As String expr = "", part = "", q_str = Chr(34) + Chr(34)

    Do While k <= Len(body)
        Dim As String ck = Mid(body, k, 1)
        If ck = Chr(34) Then
            q = Not q
            part += ck
        ElseIf (Not q) AndAlso ck = "(" Then
            p_depth += 1
            part += ck
        ElseIf (Not q) AndAlso ck = ")" Then
            p_depth -= 1
            part += ck
        ElseIf (Not q) AndAlso cbool(p_depth = 0) AndAlso cbool(ck = ";" OrElse ck = "," OrElse ck = "&") Then
            ' Keep &H, &O, &B numeric literals intact
            If ck = "&" AndAlso k < Len(body) Then
                Dim As String nxt = UCase(Mid(body, k + 1, 1))
                If nxt = "H" OrElse nxt = "O" OrElse nxt = "B" Then
                    part += ck
                    k += 1
                    Continue Do
                End If
            End If

            If Len(Trim(part)) > 0 Then
                Dim As String wrapped = "XB_Str(" + Trim(part) + ")"
                If Len(expr) > 0 Then expr += " + "
                expr += wrapped
                If ck = "," Then
                    expr += " + Space(Max(1, 14 - (Len(" + wrapped + ") Mod 14)))"
                End If
                part = ""
            ElseIf ck = "," Then
                If Len(expr) > 0 Then expr += " + "
                expr += "Space(14)"
            End If
        ElseIf (Not q) AndAlso UCase(Mid(body, k, 4)) = "TAB(" Then
            Dim As Integer t_end = InStr(k, body, ")")
            If t_end > k Then
                part += Chr(34) + "   " + Chr(34)
                k = t_end
            End If
        Else
            part += ck
        End If
        k += 1
    Loop

    ' Flush the final item after the last delimiter
    If Len(Trim(part)) > 0 Then
        If Len(expr) > 0 Then expr += " + "
        expr += "XB_Str(" + Trim(part) + ")"
    End If

    If Len(expr) = 0 Then Return q_str
    Return expr
End Function

function count_data_items(byval data_stmt as string) as integer
    dim as string body = trim(mid(data_stmt, 6))
    if len(body) = 0 then return 0
    dim as integer items = 1
    dim as boolean in_q = false
    for i as integer = 1 to len(body)
        dim as string ch = mid(body, i, 1)
        if ch = chr(34) then
            in_q = not in_q
        elseif (not in_q) andalso ch = "," then
            items += 1
        end if
    next i
    return items
end function

function filter_read(byval code_line as string, byval line_num as integer, byval inside_sub as boolean = false) as string
    dim as string t = trim(code_line)
    if ucase(left(t, 5)) <> "READ " then return code_line

    dim as string var_list = trim(mid(t, 6))
    dim as string out_code = "", cur_var = ""
    dim as integer depth = 0
    dim as string err_msg = "* DATA ERROR" + iif(line_num > 0, " IN " + trim(str(line_num)), "")

    for k as integer = 1 to len(var_list) + 1
        dim as string ch = iif(k <= len(var_list), mid(var_list, k, 1), ",")
        if ch = "(" then depth += 1
        if ch = ")" then depth -= 1
        if ch = "," andalso depth = 0 then
            cur_var = trim(cur_var)
            if len(cur_var) > 0 then
                if len(out_code) > 0 then out_code += !"\n"
                dim as string exit_stmt = iif(inside_sub, "HW.systemRunning = False : Exit Sub", "goto L_PROGRAM_EXIT")
                out_code += "If xb_data_cursor >= XB_DATA_TOTAL Then" + !"\n" + _
                            "    XB_Print(" + chr(34) + err_msg + chr(34) + ", True)" + !"\n" + _
                            "    " + exit_stmt + !"\n" + _
                            "End If" + !"\n" + _
                            "xb_data_cursor += 1 : Read " + cur_var

            end if
            cur_var = ""
        else
            cur_var += ch
        end if
    next k

    return iif(len(out_code) > 0, out_code, code_line)
end function
	
function op_prec(byval op as string) as integer
    select case ucase(op)
        case "^"               : return 4
        case "U-", "U+"        : return 3
        case "*", "/", "\", "MOD" : return 2
        case "+", "-"          : return 1
        case else              : return 0
    end select
end function

function parenthesize_expr(byval expr as string) as string
    dim as string s = trim(expr)
    if len(s) = 0 then return s

    ' Do not alter expressions containing string literals or string variables
    if instr(s, chr(34)) > 0 orelse instr(s, "xb_string_") > 0 then return expr

    dim as string toks(200)
    dim as boolean is_op(200)
    dim as integer t_cnt = 0, i = 1, depth = 0
    dim as string cur = ""

    do while i <= len(s)
        dim as string ch = mid(s, i, 1)
        if ch = "(" then
            depth += 1
            cur += ch
        elseif ch = ")" then
            depth -= 1
            cur += ch
        elseif depth = 0 andalso instr("^*/\+-", ch) > 0 then
            ' Keep scientific notation literals like 1E-5 or 2.5E+3 intact
            dim as string prev_u = iif(len(trim(cur)) > 0, ucase(right(trim(cur), 1)), "")
            dim as string prev_2 = iif(len(trim(cur)) >= 2, ucase(mid(trim(cur), len(trim(cur)) - 1, 1)), "")
            if (ch = "-" orelse ch = "+") andalso prev_u = "E" andalso instr("0123456789.", prev_2) > 0 then
                cur += ch
                i += 1
                continue do
            end if

            if len(trim(cur)) > 0 then
                t_cnt += 1 : toks(t_cnt) = trim(cur) : is_op(t_cnt) = false
                cur = ""
            end if
            if (ch = "-" orelse ch = "+") andalso (t_cnt = 0 orelse is_op(t_cnt)) then
                t_cnt += 1 : toks(t_cnt) = "U" + ch : is_op(t_cnt) = true
            else
                t_cnt += 1 : toks(t_cnt) = ch : is_op(t_cnt) = true
            end if
        else
            cur += ch
        end if
        i += 1
    loop
    if len(trim(cur)) > 0 then
        t_cnt += 1 : toks(t_cnt) = trim(cur) : is_op(t_cnt) = false
    end if

    ' Recursively parenthesize inside (...) or function call arguments like INT(A * B + C)
    for k as integer = 1 to t_cnt
        if not is_op(k) then
            dim as string tk = toks(k)
            dim as integer p1 = instr(tk, "(")
            if p1 > 0 andalso right(tk, 1) = ")" then
                dim as string fn_prefix = left(tk, p1)
                dim as string inner = mid(tk, p1 + 1, len(tk) - p1 - 1)
                ' Split comma-separated function arguments at depth 0
                dim as string rebuilt_args = "", arg_part = ""
                dim as integer adepth = 0
                for j as integer = 1 to len(inner) + 1
                    dim as string ac = iif(j <= len(inner), mid(inner, j, 1), ",")
                    if ac = "(" then adepth += 1
                    if ac = ")" then adepth -= 1
                    if ac = "," andalso adepth = 0 then
                        if len(rebuilt_args) > 0 then rebuilt_args += ", "
                        rebuilt_args += parenthesize_expr(arg_part)
                        arg_part = ""
                    else
                        arg_part += ac
                    end if
                next j
                toks(k) = fn_prefix + rebuilt_args + ")"
            end if
        end if
    next k

    dim as string val_stk(200), op_stk(200)
    dim as integer v_sp = 0, o_sp = 0

    for k as integer = 1 to t_cnt
        if not is_op(k) then
            v_sp += 1 : val_stk(v_sp) = toks(k)
        else
            dim as string cur_op = toks(k)
            dim as integer p1 = op_prec(cur_op)
            do while o_sp > 0
                dim as integer p2 = op_prec(op_stk(o_sp))
                dim as boolean right_assoc = (left(cur_op, 1) = "U")
                if (not right_assoc andalso p2 >= p1) orelse (right_assoc andalso p2 > p1) then
                    dim as string op = op_stk(o_sp) : o_sp -= 1
                    if left(op, 1) = "U" then
                        val_stk(v_sp) = "(" + mid(op, 2) + val_stk(v_sp) + ")"
                    elseif v_sp >= 2 then
                        dim as string rhs = val_stk(v_sp) : v_sp -= 1
                        val_stk(v_sp) = "(" + val_stk(v_sp) + " " + op + " " + rhs + ")"
                    end if
                else
                    exit do
                end if
            loop
            o_sp += 1 : op_stk(o_sp) = cur_op
        end if
    next k

    do while o_sp > 0
        dim as string op = op_stk(o_sp) : o_sp -= 1
        if left(op, 1) = "U" then
            val_stk(v_sp) = "(" + mid(op, 2) + val_stk(v_sp) + ")"
        elseif v_sp >= 2 then
            dim as string rhs = val_stk(v_sp) : v_sp -= 1
            val_stk(v_sp) = "(" + val_stk(v_sp) + " " + op + " " + rhs + ")"
        end if
    loop

    return iif(v_sp = 1, val_stk(1), expr)
end function

function filter_bedmas(byval code_line as string) as string
    dim as string trimmed = trim(code_line)
    dim as string u = ucase(trimmed)

    ' Skip comments, data, prints, calls, declarations, and jumps
    if left(trimmed, 1) = "'" orelse left(u, 4) = "REM " orelse _
       left(u, 5) = "DATA " orelse left(u, 6) = "PRINT " orelse _
       left(u, 7) = "LPRINT " orelse left(u, 4) = "DIM " orelse _
       left(u, 3) = "IF " orelse left(u, 4) = "FOR " orelse _
       left(u, 5) = "GOTO " orelse left(u, 6) = "GOSUB " then
        return code_line
    end if

    ' Handle colon-separated sub-statements (e.g., from filter_multi_assign)
    dim as string out_line = "", sub_stmt = ""
    dim as integer i = 1, depth = 0
    dim as boolean in_q = false

    for i = 1 to len(trimmed) + 1
        dim as string ch = iif(i <= len(trimmed), mid(trimmed, i, 1), ":")
        if ch = chr(34) then
            in_q = not in_q
            sub_stmt += ch
        elseif not in_q then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if ch = ":" andalso depth = 0 then
                dim as string s = trim(sub_stmt)
                if len(s) > 0 then
                    ' Find top-level '=' in assignment s
                    dim as integer eq_pos = 0, d2 = 0
                    dim as boolean q2 = false
                    for j as integer = 1 to len(s)
                        dim as string c2 = mid(s, j, 1)
                        if c2 = chr(34) then
                            q2 = not q2
                        elseif not q2 then
                            if c2 = "(" then d2 += 1
                            if c2 = ")" then d2 -= 1
                            if c2 = "=" andalso d2 = 0 then eq_pos = j : exit for
                        end if
                    next j
                    if eq_pos > 1 then
                        dim as string lhs = trim(left(s, eq_pos - 1))
                        dim as string rhs = trim(mid(s, eq_pos + 1))
                        s = lhs + " = " + parenthesize_expr(rhs)
                    end if
                    if len(out_line) > 0 then out_line += " : "
                    out_line += s
                end if
                sub_stmt = ""
            else
                sub_stmt += ch
            end if
        else
            sub_stmt += ch
        end if
    next i

    return iif(len(out_line) > 0, out_line, code_line)
end function

function filter_dartmouth_norm(byval s as string) as string
    dim as string res = trim(s)
    dim as integer i = 1
    dim as boolean in_q = false

    ' Do not touch comment lines
    if left(res, 1) = "'" orelse left(res, 1) = "!" orelse ucase(left(res, 4)) = "REM " then
        return res
    end if

    do while i <= len(res)
        dim as string ch = mid(res, i, 1)
        if ch = chr(34) then
            in_q = not in_q
            i += 1
            continue do
        end if

        if not in_q then
            dim as string prev_c = iif(i > 1, mid(res, i - 1, 1), " ")
            if not is_ident_char(prev_c) then
                if ucase(mid(res, i, 3)) = "GO " then
                    dim as integer sp_p = i + 3
                    do while sp_p <= len(res) andalso mid(res, sp_p, 1) = " "
                        sp_p += 1
                    loop
                    if ucase(mid(res, sp_p, 2)) = "TO" andalso not is_ident_char(mid(res, sp_p + 2, 1)) then
                        res = left(res, i - 1) + "GOTO" + mid(res, sp_p + 2)
                    elseif ucase(mid(res, sp_p, 3)) = "SUB" andalso not is_ident_char(mid(res, sp_p + 3, 1)) then
                        res = left(res, i - 1) + "GOSUB" + mid(res, sp_p + 3)
                    end if
                elseif ucase(mid(res, i, 4)) = "DEF " then
                    dim as integer sp_p = i + 4
                    do while sp_p <= len(res) andalso mid(res, sp_p, 1) = " "
                        sp_p += 1
                    loop
                    if ucase(mid(res, sp_p, 2)) = "FN" then
                        res = left(res, i - 1) + "DEF FN" + mid(res, sp_p + 2)
                    end if
                elseif ucase(mid(res, i, 4)) = "SUB " then
                    dim as integer sp_p = i + 4
                    do while sp_p <= len(res) andalso mid(res, sp_p, 1) = " "
                        sp_p += 1
                    loop
                    if ucase(mid(res, sp_p, 3)) = "END" andalso not is_ident_char(mid(res, sp_p + 3, 1)) then
                        res = left(res, i - 1) + "SUBEND" + mid(res, sp_p + 3)
                    elseif ucase(mid(res, sp_p, 4)) = "EXIT" andalso not is_ident_char(mid(res, sp_p + 4, 1)) then
                        res = left(res, i - 1) + "SUBEXIT" + mid(res, sp_p + 4)
                    end if
                end if
            end if
        end if
        i += 1
    loop

    return res
end function

function filter_single_colon(byval s as string) as string
    dim as string res = trim(s)
    dim as string u_res = ucase(res)

    if left(res, 1) = "'" orelse left(res, 1) = "!" orelse left(u_res, 4) = "REM " then
        return res
    end if

'    if instr(u_res, "DISPLAY AT(") > 0 orelse instr(u_res, "ACCEPT AT(") > 0 then
'        return res
'    end if

    dim as integer dummy_p = 0
    if find_kw_paren(res, "DISPLAY AT", dummy_p) > 0 orelse find_kw_paren(res, "ACCEPT AT", dummy_p) > 0 then
        return res
    end if


    dim as integer i = 1, paren_depth = 0
    dim as boolean in_q = false

    do while i <= len(res)
        dim as string ch = mid(res, i, 1)
        if ch = chr(34) then
            in_q = not in_q
        elseif not in_q then
            if ch = "(" then paren_depth += 1
            if ch = ")" then paren_depth -= 1
            if ch = ":" andalso paren_depth = 0 then
                if mid(res, i + 1, 1) = ":" then
                    i += 2
                    continue do
                end if

                ' Preserve #ch: in OPEN/PRINT/INPUT/LINPUT #n:... and TI XB INPUT "PROMPT": var
                dim as string before_c = trim(left(res, i - 1))
                dim as boolean is_chan_colon = false

                ' 1. Channel colon (#1:A$), ensuring no ':' or spaces sit between # and this :
                dim as integer hash_p = instrrev(before_c, "#")
                if hash_p > 0 then
                    dim as string after_hash = trim(mid(before_c, hash_p + 1))
                    if len(after_hash) > 0 andalso instr(after_hash, ":") = 0 andalso (instr(after_hash, " ") = 0 orelse instr(ucase(after_hash), "REC ") > 0) then
                        is_chan_colon = true
                    end if
                end if

                ' 2. TI Extended BASIC INPUT "PROMPT": var / LINPUT "PROMPT": var
                if not is_chan_colon andalso right(before_c, 1) = chr(34) then
                    dim as integer open_q = instrrev(before_c, chr(34), len(before_c) - 1)
                    if open_q > 1 then
                        dim as string kw_part = ucase(trim(left(before_c, open_q - 1)))
                        if kw_part = "INPUT" orelse kw_part = "LINPUT" orelse _
                           right(kw_part, 6) = " INPUT" orelse right(kw_part, 7) = " LINPUT" then
                            is_chan_colon = true
                        end if
                    end if
                end if

                if not is_chan_colon then
                    res = left(res, i - 1) + " :: " + mid(res, i + 1)
                    i += 4
                    continue do
                end if
            end if
        end if
        i += 1
    loop

    return res
end function

function is_builtin_num_func(byval name_u as string) as boolean
    dim as string funcs = "|ABS|ACOS|ASC|ASIN|ATN|CBYTE|CDBL|CINT|CLNG|CLNGINT|COS|CSNG|" + _
                          "CUBYTE|CUINT|CULNG|CULNGINT|CUSHORT|EXP|FIX|FORK|FRE|FRAC|HEX|INT|" + _
                          "LEN|LOC|LOF|LOG|OCT|PEEK|POS|RGB|RND|RPT|SEG|SGN|SIN|SPC|SQR|STRING|" + _
                          "TAB|TAN|TIMER|VAL|"
    return instr(funcs, "|" + name_u + "|") > 0
end function

function filter_array_names(byval s as string) as string
    dim as string res = s
    dim as integer i = 1
    dim as boolean in_q = false

    do while i <= len(res)
        dim as string ch = mid(res, i, 1)
        if ch = chr(34) then
            in_q = not in_q
            i += 1
            continue do
        end if

        if (not in_q) andalso (is_ident_char(ch) <> 0) andalso (asc(ch) < 48 orelse asc(ch) > 57) then
            dim as integer start_p = i
            do while i <= len(res) andalso is_ident_char(mid(res, i, 1))
                i += 1
            loop
            dim as string id_name = mid(res, start_p, i - start_p)
            dim as string u_id = ucase(id_name)
            dim as integer look_p = i
            do while look_p <= len(res) andalso mid(res, look_p, 1) = " "
                look_p += 1
            loop

            if look_p <= len(res) andalso mid(res, look_p, 1) = "(" then
            	' Check if this is an implicit array (not already prefixed, not FN, not a built-in, not a user SUB)
                dim as boolean is_prefixed_arr = cbool(left(u_id, 10) = "XB_STRING_") orelse cbool(left(u_id, 7) = "XB_INT_")
                dim as boolean is_user_arr = (not is_user_sub(u_id)) andalso _
                              cbool(left(u_id, 7) <> "XB_ARR_") andalso cbool(left(u_id, 2) <> "FN") andalso _
                              (not is_builtin_num_func(u_id)) andalso (not is_keyword_or_func(u_id))

                if is_prefixed_arr orelse is_user_arr then

                    dim as string arr_ident = iif(is_prefixed_arr, id_name, "xb_arr_" + id_name)

                    ' Auto-DIM implicit arrays to 10 (or 10,10) if not already declared with DIM
                    if not is_already_dimmed(arr_ident) then
                        ' Count top-level commas inside (...) to detect 1D vs 2D
                        dim as integer p_scan = look_p + 1, p_depth = 1, comma_cnt = 0
                        dim as boolean q_scan = false
                        do while p_scan <= len(res) andalso p_depth > 0
                            dim as string sc = mid(res, p_scan, 1)
                            if sc = chr(34) then
                                q_scan = not q_scan
                            elseif not q_scan then
                                if sc = "(" then p_depth += 1
                                if sc = ")" then p_depth -= 1
                                if sc = "," andalso p_depth = 1 then comma_cnt += 1
                            end if
                            p_scan += 1
                        loop

                        dim as string bnd = iif(current_option_base = 1, "1 To 10", "10")
                        dim as string dims_str = iif(comma_cnt >= 1, "(" + bnd + ", " + bnd + ")", "(" + bnd + ")")
                        dim as string arr_type = " AS DOUBLE"
                        if left(lcase(arr_ident), 10) = "xb_string_" then arr_type = " AS STRING"
                        if left(lcase(arr_ident), 7) = "xb_int_" then arr_type = " AS INTEGER"

                        my_dim_counter += 1
                        my_dim_variables(my_dim_counter) = "DIM SHARED " + arr_ident + dims_str + arr_type
                    end if

                    if is_user_arr then
                        res = left(res, start_p - 1) + arr_ident + mid(res, i)
                        i = start_p + len(arr_ident)
                        continue do
                    end if
                end if
            end if
        else
            i += 1
        end if
    loop

    return res
end function

Function xb_mat_name(ByVal rawName As String) As String
    Dim n As String = Trim(rawName)
    If Left(LCase(n), 7) <> "xb_arr_" Then Return "xb_arr_" + n
    Return n
End Function

Function filter_mat(ByVal stmt As String) As String
    Dim s As String = Trim(stmt)
    If UCase(Left(s, 4)) <> "MAT " Then Return stmt

    Dim body As String = Trim(Mid(s, 5))
    Dim eqPos As Long = InStr(body, "=")
    If eqPos = 0 Then Return stmt

    Dim dst As String = xb_mat_name(Left(body, eqPos - 1))
    Dim rhs As String = Trim(Mid(body, eqPos + 1))
    If Left(rhs, 1) = "(" And Right(rhs, 1) = ")" And InStr(2, rhs, "(") = 0 Then
        rhs = Trim(Mid(rhs, 2, Len(rhs) - 2))
    End If
    Dim uRhs As String = UCase(rhs)

    ' --- MAT A = ZER / CON / IDN ---
    If uRhs = "ZER" Then
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = 0: Next _mj: Next _mi"
    ElseIf uRhs = "CON" Then
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = 1: Next _mj: Next _mi"
    ElseIf uRhs = "IDN" Then
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = IIf(_mi=_mj, 1, 0): Next _mj: Next _mi"
    End If

    ' --- MAT B = INV(A) ---
    If Left(uRhs, 4) = "INV(" And Right(uRhs, 1) = ")" Then
        Dim src As String = xb_mat_name(Mid(rhs, 5, Len(rhs) - 5))
        Return "XB_MatInv(" & src & "(), " & dst & "())"
    End If

    ' --- MAT B = TRN(A) ---
    If Left(uRhs, 4) = "TRN(" And Right(uRhs, 1) = ")" Then
        Dim src As String = xb_mat_name(Mid(rhs, 5, Len(rhs) - 5))
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = " & src & "(_mj,_mi): Next _mj: Next _mi"
    End If

    ' --- MAT R = (scalar) * M ---
    Dim starPos As Long = InStr(rhs, "*")
    If starPos > 0 And InStr(rhs, "(") > 0 Then
        Dim leftOp As String = Trim(Left(rhs, starPos - 1))
        Dim rightOp As String = Trim(Mid(rhs, starPos + 1))
        If Left(leftOp, 1) = "(" And Right(rightOp, 1) = ")" And InStr(rightOp, "(") = 0 Then
            leftOp = Mid(leftOp, 2)
            rightOp = Left(rightOp, Len(rightOp) - 1)
        End If
        rightOp = xb_mat_name(rightOp)
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = " & leftOp & " * " & rightOp & "(_mi,_mj): Next _mj: Next _mi"
    End If

    ' --- MAT C = A * B (Matrix Multiplication) ---
    If starPos > 0 Then
        Dim aMat As String = xb_mat_name(Left(rhs, starPos - 1))
        Dim bMat As String = xb_mat_name(Mid(rhs, starPos + 1))
        Return "XB_MatMul(" & aMat & "(), " & bMat & "(), " & dst & "())"
    End If

    ' --- MAT C = A + B or A - B ---
    Dim plusPos As Long = InStr(rhs, "+")
    If plusPos > 0 Then
        Dim aMat As String = xb_mat_name(Left(rhs, plusPos - 1))
        Dim bMat As String = xb_mat_name(Mid(rhs, plusPos + 1))
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = " & aMat & "(_mi,_mj) + " & bMat & "(_mi,_mj): Next _mj: Next _mi"
    End If

    Dim minusPos As Long = InStr(rhs, "-")
    If minusPos > 0 Then
        Dim aMat As String = xb_mat_name(Left(rhs, minusPos - 1))
        Dim bMat As String = xb_mat_name(Mid(rhs, minusPos + 1))
        Return "For _mi = 1 To UBound(" & dst & ",1): For _mj = 1 To UBound(" & dst & ",2): " & dst & "(_mi,_mj) = " & aMat & "(_mi,_mj) - " & bMat & "(_mi,_mj): Next _mj: Next _mi"
    End If

    Return stmt
End Function

Function filter_next(ByVal stmt As String) As String
    Dim s As String = Trim(stmt)
    If UCase(Left(s, 5)) <> "NEXT " Then Return stmt
    Dim rest As String = Trim(Mid(s, 6))
    If InStr(rest, ",") = 0 Then Return stmt

    Dim out_str As String = "", part As String = ""
    For k As Integer = 1 To Len(rest) + 1
        Dim ch As String = IIf(k <= Len(rest), Mid(rest, k, 1), ",")
        If ch = "," Then
            part = Trim(part)
            If Len(part) > 0 Then
                If Len(out_str) > 0 Then out_str += " : "
                out_str += "Next " + part
            End If
            part = ""
        Else
            part += ch
        End If
    Next k
    Return out_str
End Function

function is_numeric_data_item(byval item as string) as boolean
    dim as string s = trim(item)
    if len(s) = 0 then return false
    dim as integer i = 1
    if mid(s, 1, 1) = "+" orelse mid(s, 1, 1) = "-" then i += 1
    dim as boolean has_digit = false, has_dot = false, has_exp = false
    do while i <= len(s)
        dim as string ch = ucase(mid(s, i, 1))
                if cbool(ch >= "0") andalso cbool(ch <= "9") then
            has_digit = true
        elseif cbool(ch = ".") andalso (not has_dot) andalso (not has_exp) then
            has_dot = true
        elseif cbool(ch = "E") andalso has_digit andalso (not has_exp) then
            has_exp = true
            has_digit = false
            if i < len(s) andalso (mid(s, i + 1, 1) = "+" orelse mid(s, i + 1, 1) = "-") then i += 1
        else
            return false
        end if
        i += 1
    loop
    return has_digit
end function

function filter_data_quotes(byval stmt as string) as string
    dim as string s = trim(stmt)
    if ucase(left(s, 5)) <> "DATA " then return stmt

    dim as string body = trim(mid(s, 6))
    dim as string out_items = "", cur = ""
    dim as boolean in_q = false

    for k as integer = 1 to len(body) + 1
        dim as string ch = iif(k <= len(body), mid(body, k, 1), ",")
        if ch = chr(34) then
            in_q = not in_q
            cur += ch
        elseif ch = "," andalso (not in_q) then
            dim as string item = trim(cur)
            if len(out_items) > 0 then out_items += ","
            if len(item) >= 2 andalso left(item, 1) = chr(34) andalso right(item, 1) = chr(34) then
                out_items += item
            else
                out_items += chr(34) + item + chr(34)
            end if
            cur = ""
        else
            cur += ch
        end if
    next k

    return "DATA " + out_items
end function

function filter_for(byval stmt as string) as string
    dim as string s = trim(stmt)
    if ucase(left(s, 4)) <> "FOR " then return stmt

    static as integer for_id = 0
    dim as string rest = trim(mid(s, 5))
    dim as integer eq_p = instr(rest, "=")
    if eq_p <= 1 then return stmt

    dim as string ctrl_var = trim(left(rest, eq_p - 1))
    dim as string after_eq = trim(mid(rest, eq_p + 1))

    ' Find top-level " TO " and optional " STEP " outside quotes and parens
    dim as integer i = 1, depth = 0, to_p = 0, step_p = 0
    dim as boolean in_q = false
    do while i <= len(after_eq)
        dim as string ch = mid(after_eq, i, 1)
        if ch = chr(34) then
            in_q = not in_q
        elseif not in_q then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if depth = 0 then
                if to_p = 0 andalso ucase(mid(after_eq, i, 4)) = " TO " then
                    to_p = i
                elseif to_p > 0 andalso step_p = 0 andalso ucase(mid(after_eq, i, 6)) = " STEP " then
                    step_p = i
                    exit do
                end if
            end if
        end if
        i += 1
    loop

    if to_p = 0 then return stmt

    dim as string start_expr = trim(left(after_eq, to_p - 1))
    dim as string limit_expr = iif(step_p > 0, trim(mid(after_eq, to_p + 4, step_p - (to_p + 4))), trim(mid(after_eq, to_p + 4)))
    dim as string step_expr  = iif(step_p > 0, trim(mid(after_eq, step_p + 6)), "1")

    for_id += 1
    dim as string lim_var = "_flim_" + trim(str(for_id))
    dim as string stp_var = "_fstp_" + trim(str(for_id))

    return lim_var + " = " + limit_expr + " : " + stp_var + " = " + step_expr + " : " + _
           "For " + ctrl_var + " = " + start_expr + " To " + lim_var + " Step " + stp_var
end function

function is_user_sub(byval ident_name as string) as boolean
    dim as string u = ucase(trim(ident_name))
    for k as integer = 1 to user_sub_count
        if user_sub_names(k) = u then return true
    next k
    return false
end function

function filter_x3113_intrinsics(byval stmt as string) as string
    dim as string s = stmt
    dim as integer i = 1
    dim as boolean in_q = false

    do while i <= len(s)
        dim as string ch = mid(s, i, 1)
        if ch = chr(34) then
            in_q = not in_q
        elseif not in_q then
            dim as string u7 = ucase(mid(s, i, 7))
            if (u7 = "LBOUND(" orelse u7 = "UBOUND(") andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) then
                dim as string fb_fn = iif(left(u7, 1) = "L", "LBound(", "UBound(")
                dim as integer arg_start = i + 7
                dim as integer comma_pos = instr(arg_start, s, ",")
                dim as integer close_pos = instr(arg_start, s, ")")
                if comma_pos > arg_start andalso close_pos > comma_pos then
                    dim as string arr_name = trim(mid(s, arg_start, comma_pos - arg_start))
                    if len(arr_name) > 0 andalso left(lcase(arr_name), 7) <> "xb_arr_" then
                        arr_name = "xb_arr_" + arr_name
                    end if
                    dim as string dim_part = trim(mid(s, comma_pos + 1, close_pos - comma_pos - 1))
                    dim as string repl = fb_fn + arr_name + ", " + dim_part + ")"
                    s = left(s, i - 1) + repl + mid(s, close_pos + 1)
                    i += len(repl)
                    continue do
                end if
            end if

            if ucase(mid(s, i, 5)) = "BREAK" andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) andalso (i + 5 > len(s) orelse not is_ident_char(mid(s, i + 5, 1))) then s = left(s, i - 1) + "XB_GetBreak()" + mid(s, i + 5) : i += 13 : continue do
            if ucase(mid(s, i, 3)) = "ESC" andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) andalso (i + 3 > len(s) orelse not is_ident_char(mid(s, i + 3, 1))) then s = left(s, i - 1) + "XB_GetEsc()" + mid(s, i + 3) : i += 11 : continue do
            if ucase(mid(s, i, 4)) = "FORK" andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) andalso (i + 4 > len(s) orelse not is_ident_char(mid(s, i + 4, 1))) then
                s = left(s, i - 1) + "XB_Fork()" + mid(s, i + 4)
                i += 9
                continue do
            end if

            dim as integer pos_open = 0
            if find_kw_paren(mid(s, i), "POS", pos_open) = 1 then
                dim as integer p_start = i + pos_open
                dim as integer depth = 1, p_end = p_start, comma_cnt = 0
                dim as integer c_pos(4)
                dim as boolean q2 = false
                do while p_end <= len(s) andalso depth > 0
                    dim as string c2 = mid(s, p_end, 1)
                    if c2 = chr(34) then
                        q2 = not q2
                    elseif not q2 then
                        if c2 = "(" then depth += 1
                        if c2 = ")" then depth -= 1
                        if c2 = "," andalso depth = 1 then
                            comma_cnt += 1
                            if comma_cnt <= 4 then c_pos(comma_cnt) = p_end
                        end if
                    end if
                    if depth > 0 then p_end += 1
                loop
                if p_end <= len(s) andalso (comma_cnt = 1 orelse comma_cnt = 2) then
                    dim as string repl = ""
                    if comma_cnt = 1 then
                        dim as string a1 = trim(mid(s, p_start, c_pos(1) - p_start))
                        dim as string a2 = trim(mid(s, c_pos(1) + 1, p_end - c_pos(1) - 1))
                        repl = "InStr(1, " + a1 + ", " + a2 + ")"
                    else
                        dim as string a1 = trim(mid(s, p_start, c_pos(1) - p_start))
                        dim as string a2 = trim(mid(s, c_pos(1) + 1, c_pos(2) - c_pos(1) - 1))
                        dim as string a3 = trim(mid(s, c_pos(2) + 1, p_end - c_pos(2) - 1))
                        repl = "InStr(" + a3 + ", " + a1 + ", " + a2 + ")"
                    end if
                    s = left(s, i - 1) + repl + mid(s, p_end + 1)
                    i += len(repl)
                    continue do
                end if
            end if


            if lcase(mid(s, i, 10)) = "xb_string_" andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) then
                dim as integer id_end = i + 10
                do while id_end <= len(s) andalso is_ident_char(mid(s, id_end, 1))
                    id_end += 1
                loop
                if id_end <= len(s) andalso mid(s, id_end, 1) = "(" then
                    dim as integer p_start = id_end + 1
                    dim as integer depth = 1, p_end = p_start, colon_pos = 0
                    dim as boolean q3 = false
                    do while p_end <= len(s) andalso depth > 0
                        dim as string c3 = mid(s, p_end, 1)
                        if c3 = chr(34) then
                            q3 = not q3
                        elseif not q3 then
                            if c3 = "(" then depth += 1
                            if c3 = ")" then depth -= 1
                            if c3 = ":" andalso depth = 1 andalso colon_pos = 0 then colon_pos = p_end
                        end if
                        if depth > 0 then p_end += 1
                    loop
                    if p_end <= len(s) andalso colon_pos > p_start then
                        dim as string vname = mid(s, i, id_end - i)
                        dim as string start_e = trim(mid(s, p_start, colon_pos - p_start))
                        dim as string end_e   = trim(mid(s, colon_pos + 1, p_end - colon_pos - 1))
                        dim as string repl = "Mid(" + vname + ", " + start_e + ", (" + end_e + ") - (" + start_e + ") + 1)"
                        s = left(s, i - 1) + repl + mid(s, p_end + 1)
                        i += len(repl)
                        continue do
                    end if
                end if
            end if
        end if
        i += 1
    loop

    if option_angle_deg then
        i = 1
        in_q = false
        do while i <= len(s)
            dim as string ch = mid(s, i, 1)
            if ch = chr(34) then
                in_q = not in_q
            elseif not in_q then
                dim as string u4 = ucase(mid(s, i, 4))
                if (u4 = "SIN(" orelse u4 = "COS(" orelse u4 = "TAN(") andalso (i = 1 orelse not is_ident_char(mid(s, i - 1, 1))) then
                    dim as integer p_start = i + 4
                    dim as integer depth = 1, p_end = p_start
                    dim as boolean qd = false
                    do while p_end <= len(s) andalso depth > 0
                        dim as string cd = mid(s, p_end, 1)
                        if cd = chr(34) then
                            qd = not qd
                        elseif not qd then
                            if cd = "(" then depth += 1
                            if cd = ")" then depth -= 1
                        end if
                        if depth > 0 then p_end += 1
                    loop
                    if p_end <= len(s) then
                        dim as string arg_e = mid(s, p_start, p_end - p_start)
                        dim as string repl = left(u4, 3) + "((" + arg_e + ") * 0.017453292519943295)"
                        s = left(s, i - 1) + repl + mid(s, p_end + 1)
                        i += len(repl)
                        continue do
                    end if
                end if
            end if
            i += 1
        loop
    end if

    return s
end function

function find_kw_paren(byval s as string, byval kw as string, byref open_p as integer) as integer
    dim as string u = ucase(s), ukw = ucase(kw)
    dim as integer p = instr(u, ukw)
    do while p > 0
        dim as integer prev_ok = (p = 1) orelse (not is_ident_char(mid(s, p - 1, 1)))
        if prev_ok then
            dim as integer scan = p + len(ukw)
            do while scan <= len(s) andalso mid(s, scan, 1) = " "
                scan += 1
            loop
            if scan <= len(s) andalso mid(s, scan, 1) = "(" then
                open_p = scan
                return p
            end if
        end if
        p = instr(p + 1, u, ukw)
    loop
    open_p = 0
    return 0
end function

sub add_ref_line(byval lbl as string)
    dim as integer n = val(lbl)
    if n <= 0 then exit sub
    for i as integer = 1 to ref_line_count
        if referenced_lines(i) = n then exit sub
    next i
    ref_line_count += 1
    referenced_lines(ref_line_count) = n
end sub

function filter_ti_display_print(byval s as string) as string
    dim as string res = s
    dim as integer i = 1, depth = 0
    dim as boolean in_q = false, in_disp = false, seen_first_colon = false

    do while i <= len(res)
        dim as string ch = mid(res, i, 1)
        if ch = chr(34) then
            in_q = not in_q
            i += 1
            continue do
        end if

        if not in_q then
            if ch = "(" then
                depth += 1
            elseif ch = ")" then
                depth -= 1
            elseif depth = 0 then
                dim as string prev_c = iif(i > 1, mid(res, i - 1, 1), " ")
                if not is_ident_char(prev_c) then
                    if ucase(mid(res, i, 10)) = "DISPLAY AT" then
                        in_disp = true
                        seen_first_colon = false
                        i += 10
                        continue do
                    elseif ucase(mid(res, i, 5)) = "PRINT" andalso not is_ident_char(mid(res, i + 5, 1)) then
                        dim as integer p_scan = i + 5
                        do while p_scan <= len(res) andalso mid(res, p_scan, 1) = " "
                            p_scan += 1
                        loop
                        if mid(res, p_scan, 1) = ":" andalso mid(res, p_scan + 1, 1) <> ":" then
                            res = left(res, p_scan - 1) + " :: PRINT " + mid(res, p_scan + 1)
                            i = p_scan + 10
                            continue do
                        end if
                    end if
                end if

                if in_disp andalso ch = ":" then

                    dim as integer colons = 1
                    do while mid(res, i + colons, 1) = ":"
                        colons += 1
                    loop

                    ' Double-colon (::) ALWAYS terminates DISPLAY AT and starts a new statement
                    if colons >= 2 then
                        in_disp = false
                        seen_first_colon = false
                        i += colons
                        continue do
                    end if

                    if not seen_first_colon then
                        seen_first_colon = true
                        i += 1
                        continue do
                    end if

                    ' Keep USING <line|str>: attached to DISPLAY AT so filter_display_accept strips it cleanly
                    dim as string before_u = ucase(trim(left(res, i - 1)))
                    dim as integer u_kw = instrrev(before_u, "USING ")
                    if u_kw > 0 andalso instr(u_kw, before_u, ":") = 0 then
                        i += 1
                        continue do
                    end if

                    dim as string after_c = ltrim(mid(res, i + 1))
                    if left(after_c, 2) = "#(" then
                        after_c = "TAB(" + mid(after_c, 3)
                    end if
                    dim as string prefix_repl = " :: DISPLAY AT (xbCursorRow + 1, 1): "
                    res = left(res, i - 1) + prefix_repl + after_c
                    seen_first_colon = true
                    i += len(prefix_repl)
                    continue do
                end if
            end if
        end if
        i += 1
    loop

    return res
end function

function expand_if_block(byval s as string) as string
    dim as string t = trim(s)
    if ucase(left(t, 3)) <> "IF " orelse instr(t, "::") = 0 then return s

    dim as integer i = 4, depth = 0, then_p = 0, else_p = 0
    dim as boolean in_q = false
    do while i <= len(t)
        dim as string ch = mid(t, i, 1)
        if ch = chr(34) then
            in_q = not in_q
        elseif not in_q then
            if ch = "(" then depth += 1
            if ch = ")" then depth -= 1
            if depth = 0 then
                if then_p = 0 andalso ucase(mid(t, i, 6)) = " THEN " then
                    then_p = i
                    i += 5
                elseif then_p > 0 andalso else_p = 0 andalso ucase(mid(t, i, 6)) = " ELSE " then
                    else_p = i
                    exit do
                end if
            end if
        end if
        i += 1
    loop

 	if then_p = 0 then return s

    dim as string cond_s = trim(mid(t, 4, then_p - 4))
    dim as string then_s = iif(else_p > 0, trim(mid(t, then_p + 6, else_p - (then_p + 6))), trim(mid(t, then_p + 6)))
    dim as string else_s = iif(else_p > 0, trim(mid(t, else_p + 6)), "")

    if val(then_s) > 0 andalso asc(left(then_s, 1)) >= 48 andalso asc(left(then_s, 1)) <= 57 then
        then_s = "GOTO " + then_s
    end if
    if len(else_s) > 0 andalso val(else_s) > 0 andalso asc(left(else_s, 1)) >= 48 andalso asc(left(else_s, 1)) <= 57 then
        else_s = "GOTO " + else_s
    end if

    dim as string res = "IF " + cond_s + " THEN :: " + then_s
    if len(else_s) > 0 then res += " :: ELSE :: " + else_s
    res += " :: END IF"
    return res
end function

