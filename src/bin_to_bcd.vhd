library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bin_to_bcd is
    port (
        bin_in    : in  unsigned(13 downto 0);
        thousands : out std_logic_vector(3 downto 0);
        hundreds  : out std_logic_vector(3 downto 0);
        tens      : out std_logic_vector(3 downto 0);
        ones      : out std_logic_vector(3 downto 0)
    );
end entity bin_to_bcd;

architecture behavioral of bin_to_bcd is
begin
    process (all) is
        variable shift_reg : unsigned(29 downto 0);
    begin
        shift_reg := (others => '0');
        if not is_x(std_logic_vector(bin_in)) then
            shift_reg(13 downto 0) := bin_in;

            -- Double-Dabble (shift-and-add-3) algorithm for 14-bit binary (0..9999)
            for i in 0 to 13 loop
                if shift_reg(17 downto 14) >= 5 then
                    shift_reg(17 downto 14) := shift_reg(17 downto 14) + 3;
                end if;
                if shift_reg(21 downto 18) >= 5 then
                    shift_reg(21 downto 18) := shift_reg(21 downto 18) + 3;
                end if;
                if shift_reg(25 downto 22) >= 5 then
                    shift_reg(25 downto 22) := shift_reg(25 downto 22) + 3;
                end if;
                if shift_reg(29 downto 26) >= 5 then
                    shift_reg(29 downto 26) := shift_reg(29 downto 26) + 3;
                end if;

                shift_reg := shift_reg(28 downto 0) & '0';
            end loop;
        end if;

        thousands <= std_logic_vector(shift_reg(29 downto 26));
        hundreds  <= std_logic_vector(shift_reg(25 downto 22));
        tens      <= std_logic_vector(shift_reg(21 downto 18));
        ones      <= std_logic_vector(shift_reg(17 downto 14));
    end process;
end architecture behavioral;
