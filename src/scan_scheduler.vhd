library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity scan_scheduler is
    port (
        curr_floor   : in  unsigned(2 downto 0);
        curr_dir     : in  std_logic_vector(1 downto 0);
        is_moving    : in  std_logic;
        fire_active  : in  std_logic;
        cab_reg      : in  std_logic_vector(3 downto 0);
        up_reg       : in  std_logic_vector(2 downto 0);
        dn_reg       : in  std_logic_vector(2 downto 0);
        target_valid : out std_logic;
        target_floor : out unsigned(2 downto 0);
        next_dir     : out std_logic_vector(1 downto 0);
        serve_here   : out std_logic
    );
end entity scan_scheduler;

architecture behavioral of scan_scheduler is
begin
    process (all) is
        type floor_bits_t is array (1 to 4) of std_logic;
        variable cab      : floor_bits_t;
        variable up_b     : floor_bits_t;
        variable dn_b     : floor_bits_t;
        variable any_r    : floor_bits_t;
        variable match_up : floor_bits_t;
        variable match_dn : floor_bits_t;
        variable cf       : integer range 0 to 7;
        variable found    : boolean;
        variable tgt_f    : integer range 0 to 4;
        variable dir_v    : std_logic_vector(1 downto 0);
        variable serve_v  : std_logic;
    begin
        -- Default safe outputs
        target_valid <= '0';
        target_floor <= to_unsigned(0, 3);
        next_dir     <= DIR_IDLE;
        serve_here   <= '0';

        for f in 1 to 4 loop
            cab(f) := cab_reg(f - 1);
            if f <= 3 then
                up_b(f) := up_reg(f - 1);
            else
                up_b(f) := '0';
            end if;
            if f >= 2 then
                dn_b(f) := dn_reg(f - 2);
            else
                dn_b(f) := '0';
            end if;
            any_r(f)    := cab(f) or up_b(f) or dn_b(f);
            match_up(f) := cab(f) or up_b(f);
            match_dn(f) := cab(f) or dn_b(f);
        end loop;

        cf      := to_integer(curr_floor) when not is_x(std_logic_vector(curr_floor)) else 0;
        found   := false;
        tgt_f   := 0;
        dir_v   := DIR_IDLE;
        serve_v := '0';

        if cf >= 1 and cf <= 4 then
            if fire_active = '1' then
                if cf > 1 then
                    found := true;
                    tgt_f := 1;
                    dir_v := DIR_DOWN;
                end if;

            elsif curr_dir = DIR_UP then
                if is_moving = '0' and match_up(cf) = '1' then
                    found   := true;
                    tgt_f   := cf;
                    dir_v   := DIR_UP;
                    serve_v := '1';
                end if;

                if not found then
                    for f in 1 to 4 loop
                        if f > cf and match_up(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_UP;
                        end if;
                    end loop;
                end if;

                if not found then
                    for f in 4 downto 1 loop
                        if f > cf and dn_b(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_UP;
                        end if;
                    end loop;
                end if;

                if not found and is_moving = '0' and dn_b(cf) = '1' then
                    found   := true;
                    tgt_f   := cf;
                    dir_v   := DIR_DOWN;
                    serve_v := '1';
                end if;

                if not found then
                    for f in 4 downto 1 loop
                        if f < cf and match_dn(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_DOWN;
                        end if;
                    end loop;
                end if;

                if not found then
                    for f in 1 to 4 loop
                        if f < cf and up_b(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_DOWN;
                        end if;
                    end loop;
                end if;

            elsif curr_dir = DIR_DOWN then
                if is_moving = '0' and match_dn(cf) = '1' then
                    found   := true;
                    tgt_f   := cf;
                    dir_v   := DIR_DOWN;
                    serve_v := '1';
                end if;

                if not found then
                    for f in 4 downto 1 loop
                        if f < cf and match_dn(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_DOWN;
                        end if;
                    end loop;
                end if;

                if not found then
                    for f in 1 to 4 loop
                        if f < cf and up_b(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_DOWN;
                        end if;
                    end loop;
                end if;

                if not found and is_moving = '0' and up_b(cf) = '1' then
                    found   := true;
                    tgt_f   := cf;
                    dir_v   := DIR_UP;
                    serve_v := '1';
                end if;

                if not found then
                    for f in 1 to 4 loop
                        if f > cf and match_up(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_UP;
                        end if;
                    end loop;
                end if;

                if not found then
                    for f in 4 downto 1 loop
                        if f > cf and dn_b(f) = '1' and not found then
                            found := true;
                            tgt_f := f;
                            dir_v := DIR_UP;
                        end if;
                    end loop;
                end if;

            else -- DIR_IDLE
                if is_moving = '0' and any_r(cf) = '1' then
                    found   := true;
                    tgt_f   := cf;
                    serve_v := '1';
                    if up_b(cf) = '1' then
                        dir_v := DIR_UP;
                    elsif dn_b(cf) = '1' then
                        dir_v := DIR_DOWN;
                    else
                        dir_v := DIR_IDLE;
                    end if;
                end if;

                if not found then
                    for d in 1 to 3 loop
                        -- Check UP first on equal distance (UP priority on tie)
                        if not found and (cf + d <= 4) and any_r(cf + d) = '1' then
                            dir_v := DIR_UP;
                            for f in 1 to 4 loop
                                if f > cf and match_up(f) = '1' and not found then
                                    found := true;
                                    tgt_f := f;
                                end if;
                            end loop;
                            if not found then
                                for f in 4 downto 1 loop
                                    if f > cf and dn_b(f) = '1' and not found then
                                        found := true;
                                        tgt_f := f;
                                    end if;
                                end loop;
                            end if;
                        end if;

                        if not found and (cf - d >= 1) and any_r(cf - d) = '1' then
                            dir_v := DIR_DOWN;
                            for f in 4 downto 1 loop
                                if f < cf and match_dn(f) = '1' and not found then
                                    found := true;
                                    tgt_f := f;
                                end if;
                            end loop;
                            if not found then
                                for f in 1 to 4 loop
                                    if f < cf and up_b(f) = '1' and not found then
                                        found := true;
                                        tgt_f := f;
                                    end if;
                                end loop;
                            end if;
                        end if;
                    end loop;
                end if;
            end if;
        end if;

        if found then
            target_valid <= '1';
            target_floor <= to_unsigned(tgt_f, 3);
            next_dir     <= dir_v;
            serve_here   <= serve_v;
        end if;
    end process;
end architecture behavioral;
