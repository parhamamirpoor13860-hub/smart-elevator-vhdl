library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity clock_divider is
    generic (
        CLK_FREQ_HZ : positive := 50_000_000;
        TICK_HZ     : positive := 1
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        pause   : in  std_logic;
        tick_1s : out std_logic
    );
end entity clock_divider;

architecture behavioral of clock_divider is
    constant DIV_COUNT : positive := maximum(1, CLK_FREQ_HZ / TICK_HZ);
    signal cnt         : natural range 0 to DIV_COUNT - 1 := 0;
begin
    process (clk) is
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt     <= 0;
                tick_1s <= '0';
            elsif pause = '1' then
                -- Freeze sub-second progress while Emergency is active
                tick_1s <= '0';
            else
                if DIV_COUNT = 1 then
                    cnt     <= 0;
                    tick_1s <= '1';
                elsif cnt = DIV_COUNT - 1 then
                    cnt     <= 0;
                    tick_1s <= '1';
                else
                    cnt     <= cnt + 1;
                    tick_1s <= '0';
                end if;
            end if;
        end if;
    end process;
end architecture behavioral;
