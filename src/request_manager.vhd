library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity request_manager is
    port (
        clk              : in  std_logic;
        rst              : in  std_logic;
        cab_req          : in  std_logic_vector(3 downto 0); -- (0)=F1 .. (3)=F4
        hall_up_req      : in  std_logic_vector(2 downto 0); -- (0)=F1, (1)=F2, (2)=F3
        hall_dn_req      : in  std_logic_vector(2 downto 0); -- (0)=F2, (1)=F3, (2)=F4
        fire_active      : in  std_logic;
        emergency_active : in  std_logic;
        clear_en         : in  std_logic;
        clear_floor      : in  unsigned(2 downto 0);
        clear_cab        : in  std_logic;
        clear_up         : in  std_logic;
        clear_dn         : in  std_logic;
        cab_reg          : out std_logic_vector(3 downto 0);
        up_reg           : out std_logic_vector(2 downto 0);
        dn_reg           : out std_logic_vector(2 downto 0);
        req_count        : out unsigned(3 downto 0)
    );
end entity request_manager;

architecture behavioral of request_manager is
    signal cab_r : std_logic_vector(3 downto 0) := (others => '0');
    signal up_r  : std_logic_vector(2 downto 0) := (others => '0');
    signal dn_r  : std_logic_vector(2 downto 0) := (others => '0');
begin
    process (clk) is
        variable next_cab : std_logic_vector(3 downto 0);
        variable next_up  : std_logic_vector(2 downto 0);
        variable next_dn  : std_logic_vector(2 downto 0);
        variable cf       : natural;
    begin
        if rising_edge(clk) then
            if rst = '1' or fire_active = '1' then
                cab_r <= (others => '0');
                up_r  <= (others => '0');
                dn_r  <= (others => '0');
            elsif emergency_active = '0' then
                next_cab := cab_r;
                next_up  := up_r;
                next_dn  := dn_r;
                cf       := to_integer(clear_floor);

                if clear_en = '1' and cf >= 1 and cf <= 4 then
                    if clear_cab = '1' then
                        next_cab(cf - 1) := '0';
                    end if;
                    if clear_up = '1' and cf <= 3 then
                        next_up(cf - 1) := '0';
                    end if;
                    if clear_dn = '1' and cf >= 2 then
                        next_dn(cf - 2) := '0';
                    end if;
                end if;

                cab_r <= next_cab or cab_req;
                up_r  <= next_up  or hall_up_req;
                dn_r  <= next_dn  or hall_dn_req;
            end if;
            -- While emergency_active = '1' (and fire_active = '0'), stored requests remain frozen
        end if;
    end process;

    cab_reg <= cab_r;
    up_reg  <= up_r;
    dn_reg  <= dn_r;

    process (all) is
        variable cnt : natural range 0 to 10;
    begin
        cnt := 0;
        for i in 0 to 3 loop
            if cab_r(i) = '1' then
                cnt := cnt + 1;
            end if;
        end loop;
        for i in 0 to 2 loop
            if up_r(i) = '1' then
                cnt := cnt + 1;
            end if;
            if dn_r(i) = '1' then
                cnt := cnt + 1;
            end if;
        end loop;
        req_count <= to_unsigned(cnt, 4);
    end process;
end architecture behavioral;
