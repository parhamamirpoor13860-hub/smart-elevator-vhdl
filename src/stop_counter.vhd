library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity stop_counter is
    port (
        clk              : in  std_logic;
        rst              : in  std_logic;
        inc_en           : in  std_logic;
        emergency_active : in  std_logic;
        stop_count       : out unsigned(6 downto 0)
    );
end entity stop_counter;

architecture behavioral of stop_counter is
    signal cnt : natural range 0 to MAX_STOPS := 0;
begin
    process (clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt <= 0;
            elsif emergency_active = '0' and inc_en = '1' then
                if cnt < MAX_STOPS then
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;

    stop_count <= to_unsigned(cnt, 7);
end architecture behavioral;
